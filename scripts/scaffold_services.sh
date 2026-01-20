#!/bin/bash
set -e

# Usage: ./scaffold_services.sh <service-name> <type: go|rust>

SERVICE_NAME=$1
TYPE=$2

if [ -z "$SERVICE_NAME" ] || [ -z "$TYPE" ]; then
    echo "Usage: ./scaffold_services.sh <service-name> <type: go|rust>"
    exit 1
fi

ROOT_DIR=$(pwd)
SERVICES_DIR="$ROOT_DIR/services"
TARGET_DIR="$SERVICES_DIR/$SERVICE_NAME"

if [ -d "$TARGET_DIR" ]; then
    echo "Service $SERVICE_NAME already exists, skipping..."
    exit 0
fi

echo "Generating $SERVICE_NAME ($TYPE)..."

if [ "$TYPE" == "go" ]; then
    cp -r "$SERVICES_DIR/service-boilerplate-go" "$TARGET_DIR"
    
    # Rename module in go.mod
    sed -i "s|github.com/AtomicAds/service-boilerplate-go|github.com/AtomicAds/$SERVICE_NAME|g" "$TARGET_DIR/go.mod"
    
    # Replace in file contents
    find "$TARGET_DIR" -type f -exec sed -i "s|service-boilerplate-go|$SERVICE_NAME|g" {} +
    
elif [ "$TYPE" == "rust" ]; then
    cp -r "$SERVICES_DIR/service-boilerplate-rust" "$TARGET_DIR"
    
    # Update Cargo.toml
    sed -i "s|name = \"service-boilerplate-rust\"|name = \"$SERVICE_NAME\"|g" "$TARGET_DIR/Cargo.toml"
    
    # Replace in file contents
    find "$TARGET_DIR" -type f -exec sed -i "s|service-boilerplate-rust|$SERVICE_NAME|g" {} +

elif [ "$TYPE" == "nodejs" ]; then
    cp -r "$SERVICES_DIR/service-boilerplate-nodejs" "$TARGET_DIR"
    
    # Update package.json
    sed -i "s|\"name\": \"service-boilerplate-nodejs\"|\"name\": \"$SERVICE_NAME\"|g" "$TARGET_DIR/package.json"
    
else
    echo "Unknown type: $TYPE"
    exit 1
fi

echo "Successfully generated $SERVICE_NAME"
