#!/bin/bash
#
# Sp3ctrarec0n.sh - Personal web recon automation (structured after sumrecon)
# Usage: ./Sp3ctrarec0n.sh <domain>
#
# Only run against targets you are authorized to test.
#
# Dependencies:
#   assetfinder - https://github.com/tomnomnom/assetfinder
#   amass       - https://github.com/OWASP/Amass      (disabled by default, see step 2)
#   sublist3r   - https://github.com/aboul3la/Sublist3r
#   httprobe    - https://github.com/tomnomnom/httprobe
#   whatweb     - https://github.com/urbanadventurer/WhatWeb
#   nikto       - https://github.com/sullo/nikto
#   nmap        - https://nmap.org

set -uo pipefail

echo -e "\033[0;36m
   _____       _____      _
  / ____|     |___ /     | |
 | (___  _ __   |_ \\  ___| |_ _ __ __ _ _ __ ___  ___ ___  _ __
  \\___ \\| '_ \\ ___) |/ __| __| '__/ _\` | '__/ _ \\/ __/ _ \\| '_ \\
  ____) | |_) / __/| (__| |_| | | (_| | | |  __/ (_| (_) | | | |
 |_____/| .__/_____|\\___|\\__|_|  \\__,_|_|  \\___|\\___\\___/|_| |_|
        | |
        |_|            recon that reads between the signals
\033[0m"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

if [ -z "${1:-}" ]; then
    echo -e "${RED}[-] Usage: $0 <domain>${NC}"
    exit 1
fi

domain="$1"
outdir="recon_${domain}_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$outdir"/{whatweb,nikto}

check_tool() {
    if ! command -v "$1" &>/dev/null; then
        echo -e "${RED}[-] $1 not found - skipping this step${NC}"
        return 1
    fi
    return 0
}

echo -e "${YELLOW}[*] Starting recon on $domain${NC}"
echo -e "${YELLOW}[*] Output directory: $outdir${NC}"

# ---------------------------------------------------------------
# 1) assetfinder - passive subdomain discovery
# ---------------------------------------------------------------
if check_tool assetfinder; then
    echo -e "${GREEN}[+] Running assetfinder...${NC}"
    assetfinder --subs-only "$domain" > "$outdir/assetfinder.txt"
else
    touch "$outdir/assetfinder.txt"
fi

# ---------------------------------------------------------------
# 2) amass - DISABLED. Amass is thorough but slow/noisy, so it's
#    commented out by default. Uncomment the block below to enable it.
# ---------------------------------------------------------------
# if check_tool amass; then
#     echo -e "${GREEN}[+] Running amass...${NC}"
#     amass enum -passive -d "$domain" -o "$outdir/amass.txt"
# fi
touch "$outdir/amass.txt"   # placeholder file so the merge step below still works

# ---------------------------------------------------------------
# 3) sublist3r - passive subdomain discovery
# ---------------------------------------------------------------
if check_tool sublist3r; then
    echo -e "${GREEN}[+] Running sublist3r...${NC}"
    sublist3r -d "$domain" -o "$outdir/sublist3r.txt"
else
    touch "$outdir/sublist3r.txt"
fi

# ---------------------------------------------------------------
# Merge + dedupe all discovered subdomains
# ---------------------------------------------------------------
cat "$outdir/assetfinder.txt" "$outdir/amass.txt" "$outdir/sublist3r.txt" 2>/dev/null \
    | grep -v '^$' | sort -u > "$outdir/all_subdomains.txt"

subcount=$(wc -l < "$outdir/all_subdomains.txt")
echo -e "${YELLOW}[*] $subcount unique subdomains found${NC}"

# ---------------------------------------------------------------
# 4) httprobe - identify which subdomains are alive over http/https
# ---------------------------------------------------------------
if check_tool httprobe; then
    echo -e "${GREEN}[+] Running httprobe...${NC}"
    cat "$outdir/all_subdomains.txt" | httprobe > "$outdir/live_hosts.txt"
else
    cp "$outdir/all_subdomains.txt" "$outdir/live_hosts.txt"
fi

livecount=$(wc -l < "$outdir/live_hosts.txt")
echo -e "${YELLOW}[*] $livecount live hosts found${NC}"

# ---------------------------------------------------------------
# 5) whatweb - fingerprint each live host (tech stack, headers, CMS)
# ---------------------------------------------------------------
if check_tool whatweb; then
    echo -e "${GREEN}[+] Running whatweb...${NC}"
    while IFS= read -r host; do
        [ -z "$host" ] && continue
        safe_name=$(echo "$host" | sed 's~https\?://~~; s~/~_~g')
        whatweb -a 3 "$host" > "$outdir/whatweb/${safe_name}.txt" 2>&1
    done < "$outdir/live_hosts.txt"
fi

# ---------------------------------------------------------------
# 6) nikto - baseline web vulnerability scan per live host
# ---------------------------------------------------------------
NIKTO_MAX_SECS=480   # hard cap per host (8 min) so a slow host can't stall the whole run

if check_tool nikto; then
    echo -e "${GREEN}[+] Running nikto (capped at $((NIKTO_MAX_SECS/60)) min/host)...${NC}"
    while IFS= read -r host; do
        [ -z "$host" ] && continue
        safe_name=$(echo "$host" | sed 's~https\?://~~; s~/~_~g')
        echo -e "${YELLOW}    -> $host${NC}"
        timeout "$NIKTO_MAX_SECS" nikto -h "$host" \
            -output "$outdir/nikto/${safe_name}.txt" \
            -Format txt \
            -ask no \
            -maxtime "$((NIKTO_MAX_SECS - 30))s" \
            >/dev/null 2>&1
    done < "$outdir/live_hosts.txt"
fi

# ---------------------------------------------------------------
# 7) nmap - service/version scan against the resolved hostnames
# ---------------------------------------------------------------
if check_tool nmap; then
    echo -e "${GREEN}[+] Running nmap...${NC}"
    sed 's~https\?://~~; s~/.*$~~' "$outdir/live_hosts.txt" | sort -u > "$outdir/hosts_only.txt"
    nmap -iL "$outdir/hosts_only.txt" -T4 -sV -oN "$outdir/nmap_scan.txt"
fi

echo -e "${GREEN}[+] Recon complete. Results saved in: $outdir${NC}"
echo -e "${GREEN}[+] Sp3ctrarec0n signing off.${NC}"
