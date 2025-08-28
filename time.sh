#!/usr/bin/env bash
set -e

# Ensure running as root
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or use sudo."
  exit 1
fi

echo "Detecting installed PostgreSQL version..."
PG_MAJOR=$(psql -V | awk '{print $3}' | cut -d. -f1)

if ! dpkg -l | grep -q "postgresql-$PG_MAJOR"; then
  echo "PostgreSQL $PG_MAJOR is not installed. Install it first."
  exit 1
fi

echo "Detected PostgreSQL version: $PG_MAJOR"

echo "Adding TimescaleDB repository for Debian 12..."
apt update
apt install -y gnupg wget apt-transport-https lsb-release

wget --quiet -O - https://packagecloud.io/timescale/timescaledb/gpgkey \
  | apt-key add -

echo "deb https://packagecloud.io/timescale/timescaledb/debian/ bookworm main" \
  > /etc/apt/sources.list.d/timescaledb.list

apt update

TSDB_PKG="timescaledb-2-postgresql-$PG_MAJOR"
echo "Installing $TSDB_PKG..."
apt install -y ${TSDB_PKG}

echo "Enabling TimescaleDB in postgresql.conf..."
PG_CONF="/etc/postgresql/$PG_MAJOR/main/postgresql.conf"

if grep -q "^shared_preload_libraries" "$PG_CONF"; then
  sed -i "s/^shared_preload_libraries.*/shared_preload_libraries = 'timescaledb'/" "$PG_CONF"
else
  echo "shared_preload_libraries = 'timescaledb'" >> "$PG_CONF"
fi

echo "Restarting PostgreSQL..."
systemctl restart postgresql

echo "You should now enable extension in your database:"
echo "  sudo -u postgres psql -d your_database -c \"CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE;\""

echo "Installation complete. TimescaleDB is ready."
