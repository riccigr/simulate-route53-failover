#!/bin/bash

# AWS Global API POC - Destroy Script
# Remove todos os recursos da POC em ordem correta

set -e

echo "🗑️  Iniciando destruição da POC Global API..."
echo "⚠️  ATENÇÃO: Isso vai deletar TODOS os recursos da POC!"
echo ""

# Confirmação
read -p "Tem certeza que deseja continuar? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "❌ Operação cancelada."
    exit 1
fi

echo ""
echo "🚀 Iniciando destruição em 5 segundos..."
sleep 5

# 1. Deletar Route 53 primeiro (remove health checks e DNS records)
echo "🌐 Deletando Route 53 Global DNS..."
aws cloudformation delete-stack \
  --stack-name global-api-route53 \
  --region us-east-1

echo "⏳ Aguardando Route 53 stack ser deletada..."
aws cloudformation wait stack-delete-complete \
  --stack-name global-api-route53 \
  --region us-east-1

echo "✅ Route 53 deletado!"

# 2. Deletar Região Primária
echo "📍 Deletando Primary Region (us-east-1)..."
aws cloudformation delete-stack \
  --stack-name global-api-primary \
  --region us-east-1

# 3. Deletar Região Secundária (em paralelo)
echo "📍 Deletando Secondary Region (ap-southeast-1)..."
aws cloudformation delete-stack \
  --stack-name global-api-secondary \
  --region ap-southeast-1

# 4. Aguardar ambas as regiões serem deletadas
echo "⏳ Aguardando Primary Region ser deletada..."
aws cloudformation wait stack-delete-complete \
  --stack-name global-api-primary \
  --region us-east-1

echo "✅ Primary region deletada!"

echo "⏳ Aguardando Secondary Region ser deletada..."
aws cloudformation wait stack-delete-complete \
  --stack-name global-api-secondary \
  --region ap-southeast-1

echo "✅ Secondary region deletada!"

echo ""
echo "🎉 Destruição concluída com sucesso!"
echo ""
echo "🗑️  Recursos removidos:"
echo "   ✅ Route 53 Health Checks"
echo "   ✅ Route 53 DNS Records"
echo "   ✅ CloudWatch Alarms"
echo "   ✅ CloudFront Distributions"
echo "   ✅ API Gateways"
echo "   ✅ Lambda Functions"
echo "   ✅ IAM Roles"
echo "   ✅ Custom Domain Names"
echo ""
echo "⚠️  Recursos que podem permanecer:"
echo "   - ACM Certificates (criados manualmente)"
echo "   - Route 53 Hosted Zone (criada manualmente)"
echo "   - CloudWatch Logs (retenção automática)"
echo ""
echo "💡 Para verificar se tudo foi removido:"
echo "   aws cloudformation list-stacks --region us-east-1 | grep global-api"
echo "   aws cloudformation list-stacks --region ap-southeast-1 | grep global-api"
