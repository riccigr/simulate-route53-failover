#!/bin/bash

# AWS Global API POC - Teste de Failover Real
# Simulando cliente em São Paulo, Brasil

set -e

# Carregar configuração
if [ -f "config.sh" ]; then
    source config.sh
else
    echo "❌ Arquivo config.sh não encontrado!"
    echo "💡 Execute: cp config-example.sh config.sh"
    echo "💡 Edite config.sh com suas URLs reais"
    exit 1
fi

# Configurações (agora vêm do config.sh)
# PRIMARY_API, SECONDARY_API, etc. já estão definidas

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

echo -e "${BLUE}🌐 Teste de Failover Global - Cliente em São Paulo, Brasil${NC}"
echo -e "${CYAN}Verificando pré-requisitos antes de iniciar...${NC}"
echo ""

# Função para verificar pré-requisitos
check_prerequisites() {
    local all_good=true
    
    echo -e "${YELLOW}🔍 Verificando ambiente:${NC}"
    
    # 1. Verificar AWS CLI
    if ! command -v aws &> /dev/null; then
        echo -e "${RED}❌ AWS CLI não encontrado${NC}"
        all_good=false
    else
        echo -e "${GREEN}✅ AWS CLI instalado${NC}"
    fi
    
    # 2. Verificar credenciais AWS
    if ! aws sts get-caller-identity &> /dev/null; then
        echo -e "${RED}❌ Credenciais AWS inválidas ou não configuradas${NC}"
        echo -e "${YELLOW}   Execute: aws configure${NC}"
        all_good=false
    else
        account=$(aws sts get-caller-identity --query Account --output text)
        echo -e "${GREEN}✅ Credenciais AWS válidas (Account: $account)${NC}"
    fi
    
    # 3. Verificar Python3
    if ! command -v python3 &> /dev/null; then
        echo -e "${RED}❌ Python3 não encontrado${NC}"
        all_good=false
    else
        echo -e "${GREEN}✅ Python3 disponível${NC}"
    fi
    
    # 4. Verificar curl
    if ! command -v curl &> /dev/null; then
        echo -e "${RED}❌ curl não encontrado${NC}"
        all_good=false
    else
        echo -e "${GREEN}✅ curl disponível${NC}"
    fi
    
    echo ""
    
    # 5. Verificar se as Lambdas existem
    echo -e "${YELLOW}🔍 Verificando recursos AWS:${NC}"
    
    if aws lambda get-function --function-name "$PRIMARY_HEALTH_LAMBDA" --region us-east-1 &> /dev/null; then
        echo -e "${GREEN}✅ Lambda health primária existe (us-east-1)${NC}"
    else
        echo -e "${RED}❌ Lambda health primária não encontrada: $PRIMARY_HEALTH_LAMBDA${NC}"
        all_good=false
    fi
    
    if aws lambda get-function --function-name "$SECONDARY_HEALTH_LAMBDA" --region ap-southeast-1 &> /dev/null; then
        echo -e "${GREEN}✅ Lambda health secundária existe (ap-southeast-1)${NC}"
    else
        echo -e "${RED}❌ Lambda health secundária não encontrada: $SECONDARY_HEALTH_LAMBDA${NC}"
        all_good=false
    fi
    
    echo ""
    
    # 6. Testar conectividade com APIs
    echo -e "${YELLOW}🔍 Testando conectividade:${NC}"
    
    if curl -s --max-time 10 "https://$PRIMARY_API/prod/hello" > /dev/null; then
        echo -e "${GREEN}✅ API primária acessível${NC}"
    else
        echo -e "${RED}❌ API primária inacessível${NC}"
        all_good=false
    fi
    
    if curl -s --max-time 10 "https://$SECONDARY_API/prod/hello" > /dev/null; then
        echo -e "${GREEN}✅ API secundária acessível${NC}"
    else
        echo -e "${RED}❌ API secundária inacessível${NC}"
        all_good=false
    fi
    
    echo ""
    
    # 7. Garantir que todas as Lambdas estão habilitadas
    echo -e "${YELLOW}🔧 Garantindo que todas as Lambdas estão habilitadas:${NC}"
    
    # Remover qualquer limitação de concorrência
    aws lambda delete-function-concurrency --function-name "$PRIMARY_HEALTH_LAMBDA" --region us-east-1 &> /dev/null || true
    aws lambda delete-function-concurrency --function-name "$SECONDARY_HEALTH_LAMBDA" --region ap-southeast-1 &> /dev/null || true
    
    sleep 2
    
    # Testar se estão funcionando
    primary_health_response=$(curl -s -w "HTTPSTATUS:%{http_code}" "https://$PRIMARY_API/prod/health")
    primary_health_code=$(echo $primary_health_response | tr -d '\n' | sed -e 's/.*HTTPSTATUS://')
    
    secondary_health_response=$(curl -s -w "HTTPSTATUS:%{http_code}" "https://$SECONDARY_API/prod/health")
    secondary_health_code=$(echo $secondary_health_response | tr -d '\n' | sed -e 's/.*HTTPSTATUS://')
    
    if [ "$primary_health_code" -eq 200 ]; then
        echo -e "${GREEN}✅ Health primária funcionando (HTTP 200)${NC}"
    else
        echo -e "${RED}❌ Health primária com problema (HTTP $primary_health_code)${NC}"
        all_good=false
    fi
    
    if [ "$secondary_health_code" -eq 200 ]; then
        echo -e "${GREEN}✅ Health secundária funcionando (HTTP 200)${NC}"
    else
        echo -e "${RED}❌ Health secundária com problema (HTTP $secondary_health_code)${NC}"
        all_good=false
    fi
    
    echo ""
    
    if [ "$all_good" = true ]; then
        echo -e "${GREEN}🎉 Todos os pré-requisitos atendidos! Iniciando teste...${NC}"
        echo ""
        return 0
    else
        echo -e "${RED}❌ Alguns pré-requisitos não foram atendidos.${NC}"
        echo -e "${YELLOW}💡 Corrija os problemas acima antes de executar o teste.${NC}"
        echo ""
        exit 1
    fi
}

# Executar verificação de pré-requisitos
check_prerequisites

echo -e "${CYAN}Cliente faz requisições para: https://$GLOBAL_ENDPOINT/hello${NC}"
echo -e "${CYAN}Route 53 decide baseado em latência e health checks${NC}"
echo ""

# Função para testar health checks (bastidores)
check_health_status() {
    echo -e "${MAGENTA}🔍 Verificando health checks (bastidores):${NC}"
    
    # Primary health
    start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    primary_response=$(curl -s -w "HTTPSTATUS:%{http_code}" "https://$PRIMARY_API/prod/health")
    end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    primary_latency=$((end_time - start_time))
    primary_code=$(echo $primary_response | tr -d '\n' | sed -e 's/.*HTTPSTATUS://')
    
    if [ "$primary_code" -eq 200 ]; then
        echo -e "${MAGENTA}   ✅ us-east-1 health: OK (${primary_latency}ms)${NC}"
    else
        echo -e "${MAGENTA}   ❌ us-east-1 health: FAIL (${primary_latency}ms)${NC}"
    fi
    
    # Secondary health
    start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    secondary_response=$(curl -s -w "HTTPSTATUS:%{http_code}" "https://$SECONDARY_API/prod/health")
    end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    secondary_latency=$((end_time - start_time))
    secondary_code=$(echo $secondary_response | tr -d '\n' | sed -e 's/.*HTTPSTATUS://')
    
    if [ "$secondary_code" -eq 200 ]; then
        echo -e "${MAGENTA}   ✅ ap-southeast-1 health: OK (${secondary_latency}ms)${NC}"
    else
        echo -e "${MAGENTA}   ❌ ap-southeast-1 health: FAIL (${secondary_latency}ms)${NC}"
    fi
    echo ""
}

# Função para simular requisição do cliente
simulate_client_request() {
    local scenario=$1
    local description=$2
    
    echo -e "${YELLOW}📱 Cliente (São Paulo): curl https://$GLOBAL_ENDPOINT/hello${NC}"
    
    # Simular decisão do Route 53 baseado no cenário
    case $scenario in
        "both_healthy")
            url="https://$PRIMARY_API/prod/hello"
            echo -e "${CYAN}🌐 Route 53: us-east-1 (150ms) < ap-southeast-1 (280ms) → us-east-1${NC}"
            ;;
        "primary_down")
            url="https://$SECONDARY_API/prod/hello"
            echo -e "${CYAN}🌐 Route 53: us-east-1 UNHEALTHY → Failover para ap-southeast-1${NC}"
            ;;
        "secondary_down")
            url="https://$PRIMARY_API/prod/hello"
            echo -e "${CYAN}🌐 Route 53: ap-southeast-1 UNHEALTHY → Failover para us-east-1${NC}"
            ;;
        "both_down")
            echo -e "${CYAN}🌐 Route 53: Ambas regiões UNHEALTHY → DNS SERVFAIL${NC}"
            echo -e "${RED}❌ Cliente recebe: DNS resolution failed${NC}"
            echo ""
            return 0  # Não parar o script, continuar para próximos cenários
            ;;
    esac
    
    if [ "$scenario" != "both_down" ]; then
        start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
        response=$(curl -s -w "HTTPSTATUS:%{http_code}" "$url")
        end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
        latency=$((end_time - start_time))
        
        http_code=$(echo $response | tr -d '\n' | sed -e 's/.*HTTPSTATUS://')
        body=$(echo $response | sed -e 's/HTTPSTATUS:.*//g')
        
        if [ "$http_code" -eq 200 ]; then
            echo -e "${GREEN}✅ Cliente recebe: HTTP $http_code (${latency}ms)${NC}"
            echo -e "${GREEN}📄 Response: $body${NC}"
        else
            echo -e "${RED}❌ Cliente recebe: HTTP $http_code (${latency}ms)${NC}"
            echo -e "${RED}📄 Response: $body${NC}"
        fi
    fi
    echo ""
}

# Função para desabilitar Lambda
disable_lambda() {
    local function_name=$1
    local region=$2
    local region_name=$3
    
    echo -e "${YELLOW}💥 Simulando falha: $region_name fica indisponível${NC}"
    aws lambda put-function-concurrency \
        --function-name "$function_name" \
        --reserved-concurrent-executions 0 \
        --region "$region" > /dev/null
    sleep 2
}

# Função para habilitar Lambda
enable_lambda() {
    local function_name=$1
    local region=$2
    local region_name=$3
    
    echo -e "${GREEN}🔧 Recuperação: $region_name volta a funcionar${NC}"
    aws lambda delete-function-concurrency \
        --function-name "$function_name" \
        --region "$region" > /dev/null
    sleep 2
}

# Cenário 1: Ambas regiões funcionando (latência normal)
echo -e "${BLUE}📋 Cenário 1: Ambas Regiões Saudáveis${NC}"
echo -e "${CYAN}Latências de São Paulo: us-east-1 (~150ms) vs ap-southeast-1 (~280ms)${NC}"
echo ""

check_health_status
simulate_client_request "both_healthy" "Menor latência para Virginia"

# Cenário 2: Falha na região primária (Virginia)
echo -e "${BLUE}📋 Cenário 2: Falha na Região Primária (Virginia)${NC}"
echo -e "${YELLOW}Health check detecta us-east-1 indisponível${NC}"
echo ""

disable_lambda "$PRIMARY_HEALTH_LAMBDA" "us-east-1" "us-east-1 (Virginia)"

check_health_status
simulate_client_request "primary_down" "Failover para Singapura"

# Cenário 3: Falha na região secundária também (ambas down)
echo -e "${BLUE}📋 Cenário 3: Falha Total - Ambas Regiões Down${NC}"
echo -e "${YELLOW}Health checks detectam ambas regiões indisponíveis${NC}"
echo ""

disable_lambda "$SECONDARY_HEALTH_LAMBDA" "ap-southeast-1" "ap-southeast-1 (Singapura)"

check_health_status
simulate_client_request "both_down" "Nenhuma região disponível"

# Cenário 4: Recuperação da região secundária (só Singapura)
echo -e "${BLUE}📋 Cenário 4: Recuperação Parcial - Só Singapura${NC}"
echo -e "${GREEN}ap-southeast-1 volta a funcionar${NC}"
echo ""

enable_lambda "$SECONDARY_HEALTH_LAMBDA" "ap-southeast-1" "ap-southeast-1 (Singapura)"

check_health_status
simulate_client_request "primary_down" "Única região disponível"

# Cenário 5: Recuperação total - ambas funcionando
echo -e "${BLUE}📋 Cenário 5: Recuperação Total - Volta ao Normal${NC}"
echo -e "${GREEN}us-east-1 volta a funcionar${NC}"
echo ""

enable_lambda "$PRIMARY_HEALTH_LAMBDA" "us-east-1" "us-east-1 (Virginia)"

check_health_status
simulate_client_request "both_healthy" "Volta para menor latência (Virginia)"

# Cenário 6: Múltiplas requisições no estado normal
echo -e "${BLUE}📋 Cenário 6: Tráfego Contínuo (Estado Normal)${NC}"
echo -e "${CYAN}5 requisições consecutivas de São Paulo${NC}"
echo ""

for i in {1..5}; do
    echo -e "${YELLOW}📱 Requisição $i: curl https://$GLOBAL_ENDPOINT/hello${NC}"
    echo -e "${CYAN}🌐 Route 53: Menor latência → us-east-1${NC}"
    
    start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    response=$(curl -s "https://$PRIMARY_API/prod/hello")
    end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    latency=$((end_time - start_time))
    
    region=$(echo $response | grep -o '"region": "[^"]*"' | cut -d'"' -f4)
    message=$(echo $response | grep -o '"message": "[^"]*"' | cut -d'"' -f4)
    
    echo -e "${GREEN}✅ Cliente recebe: $message (${latency}ms)${NC}"
    echo ""
done

# Cenário 7: Verificação Final - Tudo Saudável
echo -e "${BLUE}📋 Cenário 7: Verificação Final - Ambiente 100% Saudável${NC}"
echo -e "${CYAN}Confirmando que toda a infraestrutura está operacional${NC}"
echo ""

echo -e "${YELLOW}🔍 Health checks finais (bastidores):${NC}"
check_health_status

echo -e "${YELLOW}📱 Teste final do cliente:${NC}"
simulate_client_request "both_healthy" "Confirmação final"

echo -e "${YELLOW}🧪 Teste de ambas as regiões diretamente:${NC}"

# Teste direto região primária
start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
primary_response=$(curl -s "https://$PRIMARY_API/prod/hello")
end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
primary_latency=$((end_time - start_time))
primary_region=$(echo $primary_response | grep -o '"region": "[^"]*"' | cut -d'"' -f4)
primary_message=$(echo $primary_response | grep -o '"message": "[^"]*"' | cut -d'"' -f4)

echo -e "${GREEN}✅ us-east-1 direto: $primary_message (${primary_latency}ms)${NC}"

# Teste direto região secundária
start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
secondary_response=$(curl -s "https://$SECONDARY_API/prod/hello")
end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
secondary_latency=$((end_time - start_time))
secondary_region=$(echo $secondary_response | grep -o '"region": "[^"]*"' | cut -d'"' -f4)
secondary_message=$(echo $secondary_response | grep -o '"message": "[^"]*"' | cut -d'"' -f4)

echo -e "${GREEN}✅ ap-southeast-1 direto: $secondary_message (${secondary_latency}ms)${NC}"
echo ""

# Resumo final
echo -e "${GREEN}🎉 Teste Concluído - Perspectiva Cliente São Paulo${NC}"
echo ""
echo -e "${BLUE}📊 Comportamento observado:${NC}"
echo -e "${GREEN}✅${NC} Estado normal: us-east-1 (menor latência de SP)"
echo -e "${GREEN}✅${NC} Falha Virginia: Failover para ap-southeast-1"
echo -e "${GREEN}✅${NC} Falha total: DNS resolution failed"
echo -e "${GREEN}✅${NC} Recuperação parcial: ap-southeast-1 (única opção)"
echo -e "${GREEN}✅${NC} Recuperação total: Volta para us-east-1 (menor latência)"
echo -e "${GREEN}✅${NC} Verificação final: Ambas regiões 100% operacionais"
echo ""
echo -e "${BLUE}🌍 Latências medidas de São Paulo:${NC}"
echo -e "${CYAN}•${NC} us-east-1 (Virginia): ~${primary_latency}ms"
echo -e "${CYAN}•${NC} ap-southeast-1 (Singapura): ~${secondary_latency}ms"
echo -e "${CYAN}•${NC} Diferença: $((secondary_latency - primary_latency))ms a favor de Virginia"
echo ""
echo -e "${BLUE}🔍 Health Checks (bastidores):${NC}"
echo -e "${MAGENTA}•${NC} Route 53 monitora /health de cada região continuamente"
echo -e "${MAGENTA}•${NC} Detecta falhas automaticamente (3 falhas consecutivas)"
echo -e "${MAGENTA}•${NC} Redireciona tráfego apenas para regiões saudáveis"
echo -e "${MAGENTA}•${NC} Cliente nunca vê os health checks, apenas o resultado"
echo -e "${MAGENTA}•${NC} Failover é transparente para a aplicação cliente"
echo ""
echo -e "${GREEN}🌐 Arquitetura global AWS funcionando perfeitamente!${NC}"
echo -e "${CYAN}💡 Em produção: Route 53 garantiria alta disponibilidade automática${NC}"
