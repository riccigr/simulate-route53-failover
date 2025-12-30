#!/bin/bash

# AWS Global API POC - Deploy Script (Simplified)
# Deploy sem certificados ou custom domains

set -e

# Configurações
DOMAIN_NAME="api-poc.example.com"
HOSTED_ZONE_ID="${HOSTED_ZONE_ID:-}"  # Defina via variável de ambiente se necessário

echo "🚀 Iniciando deploy da POC Global API (Simplificada)..."

# 1. Deploy Região Primária
echo "📍 Deploying Primary Region (us-east-1)..."
aws cloudformation deploy \
  --template-file primary-region.yaml \
  --stack-name global-api-primary \
  --capabilities CAPABILITY_IAM \
  --region us-east-1

echo "✅ Primary region deployed!"

# 2. Deploy Região Secundária
echo "📍 Deploying Secondary Region (ap-southeast-1)..."
aws cloudformation deploy \
  --template-file secondary-region.yaml \
  --stack-name global-api-secondary \
  --capabilities CAPABILITY_IAM \
  --region ap-southeast-1

echo "✅ Secondary region deployed!"

# 3. Obter URLs das regiões
echo "🔍 Getting API Gateway and CloudFront URLs..."

PRIMARY_API=$(aws cloudformation describe-stacks \
  --stack-name global-api-primary \
  --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayUrl`].OutputValue' \
  --output text --region us-east-1 | sed 's|https://||')

SECONDARY_API=$(aws cloudformation describe-stacks \
  --stack-name global-api-secondary \
  --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayUrl`].OutputValue' \
  --output text --region ap-southeast-1 | sed 's|https://||')

PRIMARY_CF=$(aws cloudformation describe-stacks \
  --stack-name global-api-primary \
  --query 'Stacks[0].Outputs[?OutputKey==`CloudFrontUrl`].OutputValue' \
  --output text --region us-east-1 | sed 's|https://||')

SECONDARY_CF=$(aws cloudformation describe-stacks \
  --stack-name global-api-secondary \
  --query 'Stacks[0].Outputs[?OutputKey==`CloudFrontUrl`].OutputValue' \
  --output text --region ap-southeast-1 | sed 's|https://||')

echo "Primary API Gateway: $PRIMARY_API"
echo "Secondary API Gateway: $SECONDARY_API"
echo "Primary CloudFront: $PRIMARY_CF"
echo "Secondary CloudFront: $SECONDARY_CF"

# 4. Deploy Route 53 (opcional - só se tiver Hosted Zone)
if [ -n "$HOSTED_ZONE_ID" ]; then
    echo "🌐 Deploying Route 53 Global DNS..."
    aws cloudformation deploy \
      --template-file route53-global.yaml \
      --stack-name global-api-route53 \
      --parameter-overrides \
        DomainName=$DOMAIN_NAME \
        HostedZoneId=$HOSTED_ZONE_ID \
        PrimaryApiGatewayUrl=$PRIMARY_API \
        SecondaryApiGatewayUrl=$SECONDARY_API \
        PrimaryCloudFrontDomain=$PRIMARY_CF \
        SecondaryCloudFrontDomain=$SECONDARY_CF \
      --region us-east-1
    
    echo "✅ Route 53 deployed!"
    
    echo ""
    echo "🎉 Deploy concluído! URLs disponíveis:"
    echo ""
    echo "🔗 Global API (Route 53):"
    echo "   https://$DOMAIN_NAME/hello"
    echo "   https://$DOMAIN_NAME/health"
else
    echo "⚠️  Pulando Route 53 (configure HOSTED_ZONE_ID no script)"
    
    echo ""
    echo "🎉 Deploy concluído! URLs disponíveis:"
fi

echo ""
echo "🔗 Direct APIs (sempre funcionam):"
echo "   Primary:   https://$PRIMARY_API/hello"
echo "   Secondary: https://$SECONDARY_API/hello"
echo ""
echo "🔗 CloudFront URLs (cache + performance):"
echo "   Primary:   https://$PRIMARY_CF/hello"
echo "   Secondary: https://$SECONDARY_CF/hello"
echo ""
echo "🧪 Teste com:"
echo "   curl https://$PRIMARY_CF/hello"
echo "   curl https://$SECONDARY_CF/hello"
echo ""
echo "⚠️  Aguarde ~5 minutos para CloudFront distributions ficarem ativas"

# 5. Criar config.sh automaticamente
echo ""
echo "📝 Criando config.sh com URLs reais..."
cat > config.sh << EOF
#!/bin/bash

# URLs dos API Gateways (geradas automaticamente pelo deploy)
export PRIMARY_API="$PRIMARY_API"
export SECONDARY_API="$SECONDARY_API"

# Nomes das Lambdas (padrão - não alterar)
export PRIMARY_HEALTH_LAMBDA="global-api-primary-health-function"
export SECONDARY_HEALTH_LAMBDA="global-api-secondary-health-function"

# Endpoint global
export GLOBAL_ENDPOINT="$DOMAIN_NAME"
EOF

chmod +x config.sh
echo "✅ config.sh criado com URLs reais!"
echo "   Agora você pode executar: ./test-failover-enhanced.sh"
