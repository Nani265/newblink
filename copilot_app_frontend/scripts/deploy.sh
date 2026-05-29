#!/bin/bash

# Sapience Dashboard Deployment Script
# Usage: ./scripts/deploy.sh [environment]
# Environments: production (default), staging, development

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
ENV=${1:-production}
DEPLOY_DIR="/var/www/html"

# Environment-specific settings
case $ENV in
  production)
    API_URL="https://api.copilotai.click/api"
    ENABLE_LOGGING="false"
    ;;
  staging)
    API_URL="https://staging-api.copilotai.click/api"
    ENABLE_LOGGING="true"
    ;;
  development)
    API_URL="http://localhost:8081/api"
    ENABLE_LOGGING="true"
    ;;
  *)
    echo -e "${RED}Unknown environment: $ENV${NC}"
    echo "Usage: ./scripts/deploy.sh [production|staging|development]"
    exit 1
    ;;
esac

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Sapience Dashboard Deployment${NC}"
echo -e "${GREEN}Environment: ${YELLOW}$ENV${NC}"
echo -e "${GREEN}API URL: ${YELLOW}$API_URL${NC}"
echo -e "${GREEN}========================================${NC}"

# Step 1: Clean previous build
echo -e "\n${YELLOW}Step 1: Cleaning previous build...${NC}"
flutter clean

# Step 2: Get dependencies
echo -e "\n${YELLOW}Step 2: Getting dependencies...${NC}"
flutter pub get

# Step 3: Build for web
echo -e "\n${YELLOW}Step 3: Building for web (release)...${NC}"
flutter build web --release \
  --dart-define=API_URL=$API_URL \
  --dart-define=ENV=$ENV \
  --dart-define=ENABLE_LOGGING=$ENABLE_LOGGING

# Step 4: Deploy to server
echo -e "\n${YELLOW}Step 4: Deploying to $DEPLOY_DIR...${NC}"
sudo rm -rf $DEPLOY_DIR/*
sudo cp -r build/web/* $DEPLOY_DIR/

# Step 5: Set permissions
echo -e "\n${YELLOW}Step 5: Setting permissions...${NC}"
sudo chown -R www-data:www-data $DEPLOY_DIR/
sudo chmod -R 755 $DEPLOY_DIR/

# Step 6: Reload nginx (optional)
if command -v nginx &> /dev/null; then
  echo -e "\n${YELLOW}Step 6: Reloading Nginx...${NC}"
  sudo nginx -t && sudo systemctl reload nginx
fi

echo -e "\n${GREEN}========================================${NC}"
echo -e "${GREEN}Deployment completed successfully!${NC}"
echo -e "${GREEN}========================================${NC}"
