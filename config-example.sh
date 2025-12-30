#!/bin/bash

# Configuração da POC AWS Global
# Copie este arquivo para config.sh e preencha com seus valores

# URLs dos API Gateways (obtidas após deploy)
export PRIMARY_API="<YOUR-PRIMARY-API-ID>.execute-api.us-east-1.amazonaws.com"
export SECONDARY_API="<YOUR-SECONDARY-API-ID>.execute-api.ap-southeast-1.amazonaws.com"

# Nomes das Lambdas (padrão do CloudFormation)
export PRIMARY_HEALTH_LAMBDA="global-api-primary-health-function"
export SECONDARY_HEALTH_LAMBDA="global-api-secondary-health-function"

# Endpoint global (exemplo)
export GLOBAL_ENDPOINT="api-poc.example.com"
