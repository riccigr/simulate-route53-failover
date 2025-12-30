# AWS Global API Architecture POC

## 📁 Arquivos da POC

### 🔧 **Templates CloudFormation**

**`primary-region.yaml`** - Região us-east-1 (Virginia)
- 2 Lambda functions: hello-function, health-function  
- API Gateway REST API com rotas /hello e /health
- CloudFront distribution
- IAM execution role com permissões

**`secondary-region.yaml`** - Região ap-southeast-1 (Singapura)
- Estrutura idêntica à região primária
- Lambdas retornam "ap-southeast-1" nas respostas

**`route53-global.yaml`** - Serviços globais
- Health checks HTTPS para /health de cada região
- DNS records com latency-based routing
- Configuração de failover automático

### 🚀 **Scripts de Automação**

**`deploy.sh`** - Deploy completo
```bash
./deploy.sh
```
- Valida pré-requisitos (AWS CLI, credenciais)
- Deploy us-east-1 → ap-southeast-1 → Route 53
- Extrai e exibe URLs dos recursos criados

**`destroy.sh`** - Limpeza completa
```bash  
./destroy.sh
```
- Remove Route 53 records e health checks
- Remove stacks de ambas regiões em paralelo
- Aguarda confirmação de remoção

### 🧪 **Scripts de Teste**

**`test-failover.sh`** - Teste básico
- 5 cenários de failover
- Foco no endpoint /hello
- Medição de latência

**`test-failover-enhanced.sh`** - Teste completo
```bash
./test-failover-enhanced.sh
```
- 7 cenários detalhados
- Verificações de pré-requisitos
- Simulação realista de falhas
- Health checks em background

## 🎯 Como Usar

### 1️⃣ **Deploy da infraestrutura**
```bash
./deploy.sh
```

### 2️⃣ **Configurar URLs locais**
```bash
# Copiar template de configuração
cp config-example.sh config.sh

# Editar com URLs reais obtidas do deploy
nano config.sh
```

**O que configurar no config.sh:**
```bash
# URLs dos API Gateways (obtidas dos outputs do deploy)
PRIMARY_API="abc123.execute-api.us-east-1.amazonaws.com"
SECONDARY_API="def456.execute-api.ap-southeast-1.amazonaws.com"

# Nomes das Lambdas (padrão, não alterar)
PRIMARY_HEALTH_LAMBDA="global-api-primary-health-function"
SECONDARY_HEALTH_LAMBDA="global-api-secondary-health-function"

# Endpoint global (exemplo, pode manter)
GLOBAL_ENDPOINT="api-poc.example.com"
```

**Como obter as URLs:**
- Execute `./deploy.sh` primeiro
- URLs aparecem nos outputs do CloudFormation
- Ou consulte: `aws cloudformation describe-stacks --stack-name global-api-primary --region us-east-1`

### 3️⃣ **Testar failover**
```bash
./test-failover-enhanced.sh
```

### 4️⃣ **Limpar recursos**
```bash
./destroy.sh
```

## 🔧 Configuração Local (config.sh)

### ⚠️ **Obrigatório para testes**

Os scripts `test-failover*.sh` precisam do arquivo `config.sh` com URLs reais dos API Gateways.

### 📝 **Como configurar:**

1. **Copiar template:**
   ```bash
   cp config-example.sh config.sh
   ```

2. **Editar com URLs reais:**
   ```bash
   nano config.sh
   ```

3. **Estrutura do config.sh:**
   ```bash
   #!/bin/bash
   
   # URLs dos API Gateways (OBRIGATÓRIO - obtidas após deploy)
   export PRIMARY_API="abc123.execute-api.us-east-1.amazonaws.com"
   export SECONDARY_API="def456.execute-api.ap-southeast-1.amazonaws.com"
   
   # Nomes das Lambdas (padrão - não alterar)
   export PRIMARY_HEALTH_LAMBDA="global-api-primary-health-function"
   export SECONDARY_HEALTH_LAMBDA="global-api-secondary-health-function"
   
   # Endpoint global (exemplo - pode manter)
   export GLOBAL_ENDPOINT="api-poc.example.com"
   ```

### 🔍 **Como obter URLs corretas:**

**Opção 1: Após deploy (automático)**
```bash
./deploy.sh
# URLs aparecem no final do output
```

**Opção 2: Consulta manual**
```bash
# Região primária
aws cloudformation describe-stacks \
  --stack-name global-api-primary \
  --region us-east-1 \
  --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayUrl`].OutputValue' \
  --output text

# Região secundária  
aws cloudformation describe-stacks \
  --stack-name global-api-secondary \
  --region ap-southeast-1 \
  --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayUrl`].OutputValue' \
  --output text
```

**Exemplo de URLs válidas:**
```
Primary: 0co90kh3n7.execute-api.us-east-1.amazonaws.com
Secondary: fb130k1pc8.execute-api.ap-southeast-1.amazonaws.com
```

### ✅ **Validação automática:**
- Scripts verificam se `config.sh` existe
- Mostram erro claro se arquivo não encontrado
- Carregam configuração automaticamente

## 📋 Detalhes dos Arquivos

### CloudFormation Templates

**primary-region.yaml** (6.270 bytes)
- HelloFunction: Python 3.9, retorna "Hello from us-east-1!"
- HealthFunction: Python 3.9, retorna {"status": "healthy"}
- RestApi: API Gateway com deployment automático
- CloudFrontDistribution: CDN global
- LambdaExecutionRole: IAM role com logs

**secondary-region.yaml** (6.277 bytes)  
- Estrutura idêntica, respostas com "ap-southeast-1"
- Mesmo código Python, diferentes outputs

**route53-global.yaml** (4.370 bytes)
- HealthCheckPrimary: HTTPS /health us-east-1
- HealthCheckSecondary: HTTPS /health ap-southeast-1  
- DNSRecordPrimary: Latency-based us-east-1
- DNSRecordSecondary: Latency-based ap-southeast-1

### Arquivos de Configuração

**config-example.sh** (Template)
- Template com placeholders `<YOUR-API-ID>`
- Estrutura padrão para configuração local
- Versionado no Git como referência

**config.sh** (Configuração real - não versionada)
- URLs reais dos API Gateways deployados
- Carregado automaticamente pelos scripts
- Ignorado pelo Git (.gitignore)
- Obrigatório para executar testes

### Scripts de Automação

**deploy.sh** (3.530 bytes)
```bash
# Validações
aws sts get-caller-identity
python3 --version

# Deploy sequencial  
aws cloudformation deploy --template-file primary-region.yaml
aws cloudformation deploy --template-file secondary-region.yaml
aws cloudformation deploy --template-file route53-global.yaml

# Extração de URLs
aws cloudformation describe-stacks --query 'Stacks[0].Outputs'
```

**destroy.sh** (2.501 bytes)
```bash
# Remove Route 53 primeiro
aws cloudformation delete-stack --stack-name route53-global

# Remove regiões em paralelo
aws cloudformation delete-stack --stack-name aws-global-primary --region us-east-1 &
aws cloudformation delete-stack --stack-name aws-global-secondary --region ap-southeast-1 &

# Aguarda conclusão
aws cloudformation wait stack-delete-complete
```

### Scripts de Teste

**test-failover.sh** (6.572 bytes)
- 5 cenários básicos
- Foco em /hello endpoint
- Medição com Python time

**test-failover-enhanced.sh** (15.704 bytes)
- 7 cenários completos
- Verificação de pré-requisitos
- Health checks em background
- Simulação realista com concurrency=0

## 🔍 Como o test-failover-enhanced.sh Funciona

### 🛡️ **Verificações de Pré-requisitos**
```bash
check_prerequisites() {
    # 1. Ambiente: AWS CLI, Python3, curl
    # 2. Credenciais: aws sts get-caller-identity
    # 3. Recursos: Verifica se Lambdas existem
    # 4. Conectividade: Testa APIs com curl
    # 5. Estado inicial: Habilita todas as Lambdas
}
```

### 💥 **Simulação de Falhas**
**Como desabilita Lambdas:**
```bash
disable_lambda() {
    aws lambda put-function-concurrency \
        --function-name "$function_name" \
        --reserved-concurrent-executions 0 \
        --region "$region"
}
```

**O que acontece:**
- `ReservedConcurrentExecutions=0` → Lambda não pode executar
- Health function retorna HTTP 503 (Service Unavailable)
- Route 53 detecta falha após 3 tentativas (90 segundos)
- DNS failover automático para região saudável

### 🔧 **Recuperação de Falhas**
**Como reabilita Lambdas:**
```bash
enable_lambda() {
    aws lambda delete-function-concurrency \
        --function-name "$function_name" \
        --region "$region"
}
```

**O que acontece:**
- Remove limitação de concorrência
- Lambda volta a executar normalmente
- Health function retorna HTTP 200 (OK)
- Route 53 detecta recuperação e volta ao roteamento normal

### 🎯 **7 Cenários Testados**

**Cenário 1: Ambas Saudáveis**
- Nenhuma Lambda desabilitada
- Route 53: Latency-based → us-east-1 (menor latência de SP)
- Cliente: `"Hello from us-east-1!"` (~558ms)

**Cenário 2: Falha Primária**
- Desabilita: `global-api-primary-health-function` (us-east-1)
- Route 53: Detecta us-east-1 unhealthy → Failover
- Cliente: `"Hello from ap-southeast-1!"` (~1184ms)

**Cenário 3: Falha Total**
- Desabilita: Ambas health functions
- Route 53: Ambas unhealthy → DNS SERVFAIL
- Cliente: `DNS resolution failed`

**Cenário 4: Recuperação Parcial**
- Reabilita: `global-api-secondary-health-function` (ap-southeast-1)
- Route 53: Única região saudável → ap-southeast-1
- Cliente: `"Hello from ap-southeast-1!"`

**Cenário 5: Recuperação Total**
- Reabilita: `global-api-primary-health-function` (us-east-1)
- Route 53: Volta para menor latência → us-east-1
- Cliente: `"Hello from us-east-1!"`

**Cenário 6: Tráfego Contínuo**
- 5 requisições consecutivas
- Todas para us-east-1 (menor latência)
- Demonstra consistência do roteamento

**Cenário 7: Verificação Final**
- Health checks: Ambas regiões OK
- Teste direto: Confirma ambas funcionando
- Latências: Medição final de ambas regiões

### 🔍 **Health Checks em Background**
```bash
check_health_status() {
    # Testa /health de cada região
    # Mede latência com Python time
    # Mostra status: OK/FAIL + latência
    # Simula o que Route 53 vê
}
```

**O que monitora:**
- `https://PRIMARY_API/prod/health` → us-east-1
- `https://SECONDARY_API/prod/health` → ap-southeast-1
- HTTP 200 = Healthy, HTTP 503 = Unhealthy
- Latência real medida de São Paulo

### 🌐 **Simulação de Cliente**
```bash
simulate_client_request() {
    # Cliente sempre usa: api-poc.example.com
    # Route 53 decide qual região usar
    # Mede latência real com Python
    # Extrai resposta JSON da Lambda
}
```

**Decisão do Route 53 simulada:**
- **Ambas saudáveis**: Menor latência (us-east-1)
- **Primária down**: Failover (ap-southeast-1)
- **Secundária down**: Única opção (us-east-1)
- **Ambas down**: DNS SERVFAIL

### ⚡ **Comandos AWS Específicos Usados**

**Para desabilitar Lambda:**
```bash
aws lambda put-function-concurrency \
    --function-name "global-api-primary-health-function" \
    --reserved-concurrent-executions 0 \
    --region us-east-1
```

**Para reabilitar Lambda:**
```bash
aws lambda delete-function-concurrency \
    --function-name "global-api-primary-health-function" \
    --region us-east-1
```

**Para verificar se Lambda existe:**
```bash
aws lambda get-function \
    --function-name "global-api-primary-health-function" \
    --region us-east-1
```

### 📊 **Medição de Latência**
```bash
start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
response=$(curl -s "https://api.com/hello")
end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
latency=$((end_time - start_time))
```

**Latências reais medidas:**
- us-east-1: ~558ms (São Paulo → Virginia)
- ap-southeast-1: ~1184ms (São Paulo → Singapura)
- Diferença: 626ms a favor de Virginia

## 🔍 Funcionamento Interno

### Como o deploy.sh funciona:
1. **Validação**: Testa AWS CLI e credenciais
2. **us-east-1**: Deploy primary-region.yaml
3. **ap-southeast-1**: Deploy secondary-region.yaml  
4. **Global**: Deploy route53-global.yaml
5. **URLs**: Extrai endpoints dos outputs

### Como o test-failover-enhanced.sh funciona:
1. **Pré-requisitos**: AWS CLI, Python3, curl, recursos
2. **Estado inicial**: Habilita todas Lambdas
3. **Cenários**: 7 testes de failover simulando falhas
4. **Simulação**: `aws lambda put-provisioned-concurrency-config --provisioned-concurrency-config ReservedConcurrentExecutions=0`
5. **Medição**: Latência real com Python time
6. **Cleanup**: Reabilita todas as Lambdas

### Como o destroy.sh funciona:
1. **Route 53**: Remove primeiro (dependências)
2. **Paralelo**: Remove ambas regiões simultaneamente
3. **Wait**: Aguarda confirmação completa
4. **Verificação**: Lista stacks restantes

## 📊 Outputs dos Scripts

**deploy.sh produz:**
```
✅ Primary region deployed: aws-global-primary
✅ Secondary region deployed: aws-global-secondary  
✅ Route 53 deployed: route53-global

📋 Endpoints criados:
- Primary API: https://abc123.execute-api.us-east-1.amazonaws.com/prod
- Secondary API: https://def456.execute-api.ap-southeast-1.amazonaws.com/prod
```

**test-failover-enhanced.sh produz:**
```
🔍 Verificando pré-requisitos...
✅ AWS CLI configurado
✅ Recursos AWS encontrados

📋 Cenário 1: Ambas Regiões Saudáveis
🌐 Resposta: "Hello from us-east-1!" (558ms)

📋 Cenário 2: Falha na Região Primária  
🌐 Resposta: "Hello from ap-southeast-1!" (1184ms)
```

**destroy.sh produz:**
```
🗑️ Removendo Route 53 global...
🗑️ Removendo região primária...
🗑️ Removendo região secundária...
✅ Todos os recursos removidos
```
