# AWS Global API POC

Demonstração prática de arquitetura global AWS com failover automático.

## 🚀 Quick Start

```bash
# 1. Deploy
./deploy.sh

# 2. Configurar URLs
cp config-example.sh config.sh
# Editar config.sh com URLs do deploy

# 3. Testar
./test-failover-enhanced.sh

# 4. Limpar
./destroy.sh
```

## 🏗️ Arquitetura

- **Route 53**: Latency-based routing + Health checks
- **CloudFront**: CDN global
- **API Gateway**: REST APIs regionais
- **Lambda**: Functions hello + health
- **Regiões**: us-east-1 (Virginia) + ap-southeast-1 (Singapura)

## 📁 Arquivos

- `primary-region.yaml` - CloudFormation us-east-1
- `secondary-region.yaml` - CloudFormation ap-southeast-1  
- `route53-global.yaml` - DNS global + health checks
- `deploy.sh` - Deploy automatizado
- `destroy.sh` - Limpeza automatizada
- `test-failover-enhanced.sh` - Teste completo (7 cenários)
- `config-example.sh` - Template de configuração
- `config.sh` - Configuração local (criar após deploy)

## 🧪 Testes

O script `test-failover-enhanced.sh` simula:

1. **Ambas saudáveis** → us-east-1 (menor latência)
2. **Falha primária** → Failover para ap-southeast-1
3. **Falha total** → DNS SERVFAIL
4. **Recuperação parcial** → ap-southeast-1 única
5. **Recuperação total** → Volta para us-east-1
6. **Tráfego contínuo** → 5 requests consecutivos
7. **Verificação final** → Ambiente 100% OK

## ⚙️ Configuração

**Obrigatório:** Criar `config.sh` após deploy

```bash
# Copiar template
cp config-example.sh config.sh

# Editar com URLs reais
export PRIMARY_API="abc123.execute-api.us-east-1.amazonaws.com"
export SECONDARY_API="def456.execute-api.ap-southeast-1.amazonaws.com"
```

## 📊 Resultados

**Latências de São Paulo:**
- us-east-1: ~558ms
- ap-southeast-1: ~1184ms
- Diferença: 626ms a favor de Virginia

**Failover automático:** Route 53 detecta falhas e redireciona tráfego transparentemente.

## 🎯 Conceitos Demonstrados

- Latency-based routing
- Health checks automáticos
- Failover transparente
- Arquitetura multi-região
- Simulação de falhas realista
