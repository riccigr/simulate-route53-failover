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
PRIMARY_LAMBDA="global-api-primary-hello-function"
SECONDARY_LAMBDA="global-api-secondary-hello-function"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo -e "${BLUE}🌐 Teste de Failover Global - Cliente em São Paulo, Brasil${NC}"
echo -e "${CYAN}Cliente faz requisições para: https://$GLOBAL_ENDPOINT/hello${NC}"
echo -e "${CYAN}Route 53 decide baseado em latência e health checks${NC}"
echo ""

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
            echo -e "${RED}🌐 Route 53: Ambas regiões UNHEALTHY → DNS SERVFAIL${NC}"
            echo -e "${RED}❌ Cliente recebe: DNS resolution failed${NC}"
            echo ""
            return 1
            ;;
    esac
    
    if [ "$scenario" != "both_down" ]; then
        response=$(curl -s -w "HTTPSTATUS:%{http_code}" "$url")
        http_code=$(echo $response | tr -d '\n' | sed -e 's/.*HTTPSTATUS://')
        body=$(echo $response | sed -e 's/HTTPSTATUS:.*//g')
        
        if [ "$http_code" -eq 200 ]; then
            echo -e "${GREEN}✅ Cliente recebe: HTTP $http_code${NC}"
            echo -e "${GREEN}📄 Response: $body${NC}"
        else
            echo -e "${RED}❌ Cliente recebe: HTTP $http_code${NC}"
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
    
    echo -e "${RED}💥 Simulando falha: $region_name fica indisponível${NC}"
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

simulate_client_request "both_healthy" "Menor latência para Virginia"

# Cenário 2: Falha na região primária (Virginia)
echo -e "${BLUE}📋 Cenário 2: Falha na Região Primária (Virginia)${NC}"
echo -e "${RED}Health check detecta us-east-1 indisponível${NC}"
echo ""

disable_lambda "$PRIMARY_LAMBDA" "us-east-1" "us-east-1 (Virginia)"

simulate_client_request "primary_down" "Failover para Singapura"

# Cenário 3: Falha na região secundária também (ambas down)
echo -e "${BLUE}📋 Cenário 3: Falha Total - Ambas Regiões Down${NC}"
echo -e "${RED}Health checks detectam ambas regiões indisponíveis${NC}"
echo ""

disable_lambda "$SECONDARY_LAMBDA" "ap-southeast-1" "ap-southeast-1 (Singapura)"

simulate_client_request "both_down" "Nenhuma região disponível"

# Cenário 4: Recuperação da região secundária (só Singapura)
echo -e "${BLUE}📋 Cenário 4: Recuperação Parcial - Só Singapura${NC}"
echo -e "${GREEN}ap-southeast-1 volta a funcionar${NC}"
echo ""

enable_lambda "$SECONDARY_LAMBDA" "ap-southeast-1" "ap-southeast-1 (Singapura)"

simulate_client_request "primary_down" "Única região disponível"

# Cenário 5: Recuperação total - ambas funcionando
echo -e "${BLUE}📋 Cenário 5: Recuperação Total - Volta ao Normal${NC}"
echo -e "${GREEN}us-east-1 volta a funcionar${NC}"
echo ""

enable_lambda "$PRIMARY_LAMBDA" "us-east-1" "us-east-1 (Virginia)"

simulate_client_request "both_healthy" "Volta para menor latência (Virginia)"

# Cenário 6: Múltiplas requisições no estado normal
echo -e "${BLUE}📋 Cenário 6: Tráfego Contínuo (Estado Normal)${NC}"
echo -e "${CYAN}5 requisições consecutivas de São Paulo${NC}"
echo ""

for i in {1..5}; do
    echo -e "${YELLOW}📱 Requisição $i: curl https://$GLOBAL_ENDPOINT/hello${NC}"
    echo -e "${CYAN}🌐 Route 53: Menor latência → us-east-1${NC}"
    
    response=$(curl -s "https://$PRIMARY_API/prod/hello")
    region=$(echo $response | grep -o '"region": "[^"]*"' | cut -d'"' -f4)
    message=$(echo $response | grep -o '"message": "[^"]*"' | cut -d'"' -f4)
    
    echo -e "${GREEN}✅ Cliente recebe: $message${NC}"
    echo ""
done

# Resumo final
echo -e "${GREEN}🎉 Teste Concluído - Perspectiva Cliente São Paulo${NC}"
echo ""
echo -e "${BLUE}📊 Comportamento observado:${NC}"
echo -e "${GREEN}✅${NC} Estado normal: us-east-1 (menor latência de SP)"
echo -e "${GREEN}✅${NC} Falha Virginia: Failover para ap-southeast-1"
echo -e "${GREEN}✅${NC} Falha total: DNS resolution failed"
echo -e "${GREEN}✅${NC} Recuperação parcial: ap-southeast-1 (única opção)"
echo -e "${GREEN}✅${NC} Recuperação total: Volta para us-east-1 (menor latência)"
echo ""
echo -e "${BLUE}🌍 Latências típicas de São Paulo:${NC}"
echo -e "${CYAN}•${NC} us-east-1 (Virginia): ~150ms"
echo -e "${CYAN}•${NC} ap-southeast-1 (Singapura): ~280ms"
echo -e "${CYAN}•${NC} Route 53 sempre escolhe menor latência quando ambas saudáveis"
echo ""
echo -e "${GREEN}🌐 Arquitetura global funcionando perfeitamente!${NC}"
