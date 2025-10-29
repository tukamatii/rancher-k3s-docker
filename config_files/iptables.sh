#!/bin/bash

# Fail on errors and undefined variables
set -euo pipefail

# Configuration
EXT_IF="ens33"  # External interface (validate below)
LOG_PREFIX="iptables-dropped: "
LOG_LEVEL="7"
CONN_LIMIT=50
RATE_LIMIT="400/second"
TRUSTED_NETS=("172.16.40.0/26" "10.10.61.0/24" )
TRUSTED_DOCKER_NETS=("172.16.40.0/26" "10.10.61.0/24" )
ALLOWED_PORTS=( 80 443 10050 10051)
ALLOWED_DOCKER_PORTS=( 80 443 )
# ALLOWED_PORTS=( 10050 10051)
# ALLOWED_DOCKER_PORTS=( 10050 )

# Validate environment
validate_environment() {
    # Check root privileges
    [ "$(id -u)" -eq 0 ] || { echo "ERROR: Must be run as root" >&2; exit 1; }
    
    # Verify interface exists
    ip link show "$EXT_IF" >/dev/null 2>&1 || { 
        echo "ERROR: Interface $EXT_IF not found" >&2
        exit 1
    }
}

flush_rules() {
    # Flush existing rules
    iptables -P INPUT ACCEPT
    iptables -F INPUT
    iptables -F DOCKER-USER
}

setup_base_rules() {
    # Common rules for INPUT chain
    iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    iptables -A INPUT -i lo -j ACCEPT
    iptables -A INPUT -p icmp -j ACCEPT
    
    # Connection limiting
    iptables -A INPUT -p tcp --syn -m connlimit \
        --connlimit-above $CONN_LIMIT --connlimit-mask 32 \
        -j REJECT --reject-with tcp-reset
        
    iptables -A INPUT -m conntrack --ctstate RELATED,ESTABLISHED \
        -m limit --limit "$RATE_LIMIT" -j ACCEPT
}

setup_access_rules() {
    # Trusted networks
    for net in "${TRUSTED_NETS[@]}"; do
        iptables -A INPUT -s "$net" -j ACCEPT
    done
    
    # Open ports
    for port in "${ALLOWED_PORTS[@]}"; do
        iptables -A INPUT -p tcp --dport "$port" -j ACCEPT
    done
    
    # Logging and default policy
    iptables -A INPUT -m limit --limit 5/min -j LOG \
        --log-prefix "$LOG_PREFIX" --log-level "$LOG_LEVEL"
    iptables -A INPUT -j REJECT
}

setup_docker_rules() {
    # Docker-specific rules
    iptables -A DOCKER-USER -i "$EXT_IF" -m conntrack --ctstate RELATED,ESTABLISHED -j RETURN
    
    # Trusted networks
    for net in "${TRUSTED_DOCKER_NETS[@]}"; do
        iptables -A DOCKER-USER -i "$EXT_IF" -s "$net" -m conntrack --ctdir ORIGINAL -j ACCEPT
    done

    # Docker connection limiting
    iptables -A DOCKER-USER -i "$EXT_IF" -p tcp --syn -m connlimit \
        --connlimit-above $CONN_LIMIT --connlimit-mask 32 \
        -j REJECT --reject-with tcp-reset
        
    iptables -A DOCKER-USER -i "$EXT_IF" -m conntrack --ctstate RELATED,ESTABLISHED \
        -m limit --limit "$RATE_LIMIT" -j ACCEPT
    
    # Allowed container ports
    for port in "${ALLOWED_DOCKER_PORTS[@]}"; do
        iptables -A DOCKER-USER -i ${EXT_IF} -p tcp -m tcp -m \
         conntrack --ctorigdstport "$port" --ctdir ORIGINAL -j ACCEPT
    done

    # Default policies
   iptables -A DOCKER-USER -i "$EXT_IF" -m limit --limit 5/min -j LOG \
        --log-prefix "$LOG_PREFIX" --log-level "$LOG_LEVEL"
    iptables -A DOCKER-USER -i "$EXT_IF" -j DROP
    iptables -A DOCKER-USER -j RETURN
}

main() {
    validate_environment
    flush_rules
    setup_base_rules
    setup_access_rules
    setup_docker_rules
    
    # Show resulting rules
    iptables -S
    echo "Firewall rules configured successfully"
}

main