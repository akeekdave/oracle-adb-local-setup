#!/usr/bin/env bash

# Exit script immediately if any command fails
set -e

# Configuration variables
CONTAINER_NAME="adb-free"
IMAGE_NAME="container-registry.oracle.com/database/adb-free:latest-23ai"
VOLUME_NAME="adb_container_volume"
ENV_FILE=".env"

# Ensure the .env file exists before running
if [ ! -f "$ENV_FILE" ]; then
    echo "Error: Configuration file '$ENV_FILE' not found!"
    echo "Please create a .env file with WALLET_PASSWORD and ADMIN_PASSWORD."
    exit 1
fi

# Load variables from the .env file
# shellcheck source=/dev/null
export $(grep -v '^#' "$ENV_FILE" | xargs)

echo "Checking for existing container named '$CONTAINER_NAME'..."

# Stop the container if it is currently running
if [ "$(docker ps -q -f name=^/${CONTAINER_NAME}$)" ]; then
    echo "Stopping running container..."
    docker stop "$CONTAINER_NAME"
fi

# Remove the container if it exists
if [ "$(docker ps -aq -f name=^/${CONTAINER_NAME}$)" ]; then
    echo "Removing old container..."
    docker rm "$CONTAINER_NAME"
fi

# FIX 1: Fix permissions for the entire /u01 volume directory structure
echo "Ensuring correct volume permissions for Oracle user..."
docker run --rm -v "$VOLUME_NAME":/u01 alpine chown -R 54321:54321 /u01

echo "Launching Oracle ADB container..."

# Run the new container using the loaded environment variables
# FIX 2: Switched volume target from /u01/data to /u01 to allow FUSE compatibility
docker run -d \
  -p 1521:1522 \
  -p 1522:1522 \
  -p 8443:8443 \
  -p 27018:27017 \
  -e WORKLOAD_TYPE=ATP \
  -e WALLET_PASSWORD="$WALLET_PASSWORD" \
  -e ADMIN_PASSWORD="$ADMIN_PASSWORD" \
  --cap-add SYS_ADMIN \
  --device /dev/fuse \
  --name "$CONTAINER_NAME" \
  --volume "$VOLUME_NAME":/u01 \
  "$IMAGE_NAME"

echo "Container started. Waiting for Oracle Database to become healthy..."

# Health check loop: Checks the container status until it changes from "starting" to "healthy"
while true; do
    STATUS=$(docker inspect --format='{{.State.Health.Status}}' "$CONTAINER_NAME" 2>/dev/null || echo "unknown")
    
    if [ "$STATUS" == "healthy" ]; then
        echo -e "\nDatabase is ready for connections!"
        break
    elif [ "$STATUS" == "unhealthy" ]; then
        echo -e "\nContainer health check failed. Check logs for details."
        exit 1
    else
        # Print a dot every 5 seconds to show progress
        printf "."
        sleep 5
    fi
done

echo "Streaming logs now (Press Ctrl+C to exit log view without stopping the DB)..."
echo "--------------------------------------------------------------------------"
docker logs -f "$CONTAINER_NAME"
