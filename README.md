# Sp3ctrarec0n

**Recon that reads between the signals.**

Sp3ctrarec0n is a lightweight bash automation script for web reconnaissance. It chains together subdomain discovery, live-host probing, fingerprinting, vulnerability scanning, and port scanning into a single command — so a full first-pass recon on a target takes one run instead of ten.

Built and structured after [sumrecon](https://github.com/thatonetester/sumrecon) by thatonetester, with a leaner toolchain and hardened execution (bounded scan times, silent progress, clean output files).

> ⚠️ **Authorized use only.** Run this only against targets you own or have explicit written permission to test (bug bounty scope, your own lab, or a designated test app like `demo.testfire.net`). Unauthorized scanning is illegal in most jurisdictions.

---

## What it does

Sp3ctrarec0n runs the following pipeline against a target domain:

| Step | Tool | Purpose |
|---|---|---|
| 1 | [assetfinder](https://github.com/tomnomnom/assetfinder) | Passive subdomain discovery |
| 2 | [amass](https://github.com/OWASP/Amass) | Passive subdomain discovery — **disabled by default** (commented out; uncomment to enable) |
| 3 | [sublist3r](https://github.com/aboul3la/Sublist3r) | Passive subdomain discovery |
| 4 | [httprobe](https://github.com/tomnomnom/httprobe) | Filters subdomains down to live HTTP/HTTPS hosts |
| 5 | [whatweb](https://github.com/urbanadventurer/WhatWeb) | Fingerprints tech stack, CMS, and headers per host |
| 6 | [nikto](https://github.com/sullo/nikto) | Baseline web vulnerability scan per host (time-capped) |
| 7 | [nmap](https://nmap.org) | Service/version scan across resolved hosts |

All results are merged, deduplicated, and saved to a timestamped output folder in the directory you run the script from.

---

## Prerequisites

Install these tools **before** running the script, so it doesn't stop midway or prompt for input:

```bash
# assetfinder
go install github.com/tomnomnom/assetfinder@latest

# httprobe
go install github.com/tomnomnom/httprobe@latest

# sublist3r
sudo apt install sublist3r -y
# or: git clone https://github.com/aboul3la/Sublist3r.git && cd Sublist3r && pip install -r requirements.txt

# whatweb
sudo apt install whatweb -y

# nikto
sudo apt install nikto -y

# nmap
sudo apt install nmap -y

# amass (optional — only needed if you uncomment step 2)
sudo apt install amass -y
```

> All of the above are pre-installed on **Kali Linux**. If you're on Kali, you likely only need `assetfinder` and `httprobe` via `go install`.

Make sure Go binaries are on your `PATH`:

```bash
echo 'export PATH=$PATH:$(go env GOPATH)/bin' >> ~/.bashrc
source ~/.bashrc
```

The script checks for each tool at runtime and **skips** any step whose tool isn't found — it won't crash, but you'll get partial results. Run `command -v <tool>` for each one above to confirm they're all installed before your first real run.

---

## Installation

Clone the repo **into a dedicated project/target folder**, not your home directory — Sp3ctrarec0n writes all its output (subdomain lists, fingerprints, nikto reports, nmap scans) into a timestamped folder relative to wherever the script lives. Keeping one clone per engagement/target keeps results organized and avoids clutter.

```bash
mkdir -p ~/Engagements/target-name
cd ~/Engagements/target-name

git clone https://github.com/<your-username>/Sp3ctrarec0n.git
cd Sp3ctrarec0n
```

Every time you run the script from this folder, it creates a new `recon_<domain>_<timestamp>/` directory right here — so all your target's recon history stays self-contained inside `~/Engagements/target-name/Sp3ctrarec0n/`.

---

## First-time setup & usage

```bash
# 1. Make the script executable (only needed once per clone)
chmod +x Sp3ctrarec0n.sh

# 2. Run it against your target
./Sp3ctrarec0n.sh target.com
```

If a tool needs elevated privileges on your system (some nmap scan types do), run:

```bash
sudo ./Sp3ctrarec0n.sh target.com
```

### What happens next

- A folder `recon_target.com_YYYYMMDD_HHMMSS/` is created
- Subdomain results land in `assetfinder.txt`, `sublist3r.txt`, merged into `all_subdomains.txt`
- Live hosts are saved to `live_hosts.txt`
- Per-host fingerprints go into `whatweb/`
- Per-host vulnerability reports go into `nikto/` (capped at 8 min/host — no manual interrupts needed)
- Final port/service scan is saved to `nmap_scan.txt`

No prompts, no interaction required — start it and walk away.

---

## Enabling Amass

Amass is included but commented out by default (it's thorough but slow). To enable it, open `Sp3ctrarec0n.sh` and uncomment the block under **Step 2**:

```bash
if check_tool amass; then
    echo -e "${GREEN}[+] Running amass...${NC}"
    amass enum -passive -d "$domain" -o "$outdir/amass.txt"
fi
```

---

## Disclaimer

This tool is provided for educational and authorized security testing purposes only. The author is not responsible for misuse or damage caused by this tool. Always obtain explicit permission before scanning any system you do not own.

---

## Credits

Structure and workflow inspired by [sumrecon](https://github.com/thatonetester/sumrecon) by thatonetester.
