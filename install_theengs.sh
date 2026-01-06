#!/bin/bash

# Theengs Gateway Installation Script
# This script updates apt, installs pip, installs Theengs Gateway, 
# and sets it up as a systemd service.

set -e

# Configuration - Interactive collection
echo "-------------------------------------------------------"
echo "Theengs Gateway Configuration"
echo "-------------------------------------------------------"

read -p "MQTT Broker Host [127.0.0.1]: " MQTT_HOST
MQTT_HOST=${MQTT_HOST:-"127.0.0.1"}

read -p "MQTT User (leave blank if not required): " MQTT_USER

# Using -s flag for password to hide input
read -sp "MQTT Password (leave blank if not required): " MQTT_PASS
echo "" # Add newline after hidden password input

# Determine default user (avoiding root if possible)
DEFAULT_USER=$USER
if [ "$USER" = "root" ] && [ -n "$SUDO_USER" ]; then
    DEFAULT_USER=$SUDO_USER
fi

read -p "System User to run the service [$DEFAULT_USER]: " TG_USER
TG_USER=${TG_USER:-$DEFAULT_USER}


echo "-------------------------------------------------------"


echo "Starting Theengs Gateway installation..."

# 1. Update apt
echo "Updating apt packages..."
sudo apt update

# 2. Install pip (and python3-venv for modern systems)
echo "Installing python3-pip and python3-venv..."
sudo apt install -y python3-pip python3-venv

# 3. Install Theengs Gateway
# We'll use a virtual environment to avoid "externally-managed-environment" errors 
# on modern Debian/Ubuntu systems, but we'll place it in a common location.
TG_DIR="/opt/TheengsGateway"
echo "Setting up virtual environment in $TG_DIR..."
sudo mkdir -p $TG_DIR
sudo chown $USER:$USER $TG_DIR
python3 -m venv $TG_DIR/venv
$TG_DIR/venv/bin/pip install --upgrade pip
$TG_DIR/venv/bin/pip install TheengsGateway

# 4. Create systemd service
echo "Creating systemd service..."
SERVICE_FILE="/etc/systemd/system/theengsgateway.service"

# Construct the ExecStart command
EXEC_START="$TG_DIR/venv/bin/python3 -m TheengsGateway -H $MQTT_HOST"
if [ -n "$MQTT_USER" ]; then
    EXEC_START="$EXEC_START -u $MQTT_USER"
fi
if [ -n "$MQTT_PASS" ]; then
    EXEC_START="$EXEC_START -p $MQTT_PASS"
fi

cat <<EOF | sudo tee $SERVICE_FILE
[Unit]
Description=Theengs Gateway
Requires=bluetooth.target network-online.target
After=bluetooth.target network-online.target

[Service]
Restart=always
Type=simple
User=$TG_USER
ExecStart=$EXEC_START

[Install]
WantedBy=multi-user.target
EOF

# 5. Set up the service
echo "Enabling and starting the service..."
sudo systemctl daemon-reload
sudo systemctl enable theengsgateway.service
sudo systemctl start theengsgateway.service

echo "-------------------------------------------------------"
echo "Installation complete!"
echo "Service Status:"
sudo systemctl status theengsgateway.service --no-pager
echo "-------------------------------------------------------"
echo "You can check logs with: journalctl -u theengsgateway -f"
echo "To modify MQTT settings, edit $SERVICE_FILE and run:"
echo "sudo systemctl daemon-reload && sudo systemctl restart theengsgateway"
