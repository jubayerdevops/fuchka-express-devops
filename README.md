# 🥟 Fuchka Express DevOps: Jubayer's Tea Adda ☕

> Ostad · Mastering DevOps · Module 13: DevOps Monitoring & Automation Essentials
> Built by **Jubayer Hossen** · GitHub: [@jubayerdevops](https://github.com/jubayerdevops)

## 📋 Mission Progress

| # | Mission | Marks | Status |
|---|---|---|---|
| 1 | Hire the Butler | 10 | ✅ Done |
| 2 | Morning Report | 10 | ⏳ |
| 3 | Two Kitchens | 10 | ⏳ |
| 4 | Open the Shop | 20 | ⏳ |
| 5 | Eid Rush | 15 | ⏳ |
| 6 | The Night Watchman | 15 | ⏳ |
| 7 | Chaos Night | 10 | ⏳ |
| 8 | Postmortem | 10 | ⏳ |

## 🗺️ Lab Setup

| Role | Machine | Address | What runs there |
|---|---|---|---|
| Jenkins controller (Linux) | Ubuntu 24.04 VM (VirtualBox), hostname `jubayer-shop` | `http://192.168.56.10:8080` | Jenkins LTS 2.580.3, installed with **apt**, running as a **systemd** service |
| `shop` agent (label `linux`) | Same Ubuntu VM, user `shopagent` | SSH `192.168.56.10:22` | Pipeline workloads, Docker, the 3-tier app |
| Jenkins (Windows) | Windows 11 host | `http://127.0.0.1:8081` | Jenkins LTS 2.580.3, installed with the **MSI**, running as a **Windows service** |
| `accounts-pc` agent (label `windows`) | Windows 11 host | Connects to the controller over WebSocket | PowerShell jobs |

**VM networking (VirtualBox):**
- Adapter 1 = **NAT**, for internet access (apt, Docker Hub).
- Adapter 2 = **Host-only**, with the static IP `192.168.56.10/24`, so Windows always reaches the VM at the same address.

The static IP was set with NetworkManager:
```bash
sudo nmcli connection modify "<host-only connection>" ipv4.method manual ipv4.addresses 192.168.56.10/24
sudo nmcli connection up "<host-only connection>"
```

```
                ┌─────────────── Ubuntu VM  jubayer-shop (192.168.56.10) ───────────────┐
 Browser ─8080─►│  Jenkins controller ───SSH (credential: shop-ssh)───►  shop agent     │
                └──────────────▲────────────────────────────────────────────────────────┘
                               │ WebSocket (inbound, port 8080)
 Windows 11 ── accounts-pc agent            Windows Jenkins (MSI)  :8081
```

## 📁 Repository Structure

```
README.md          this file, with all screenshots embedded
app/               3-tier app (React -> Django -> Postgres) + Jenkinsfile + docker-compose.yml
jenkins/           Jenkinsfile.morning-report, .two-kitchens, .eid-rush, .eid-over, .chaos-monkey
terraform/         Eid Rush infrastructure
scripts/linux/     bash scripts
scripts/windows/   PowerShell scripts
zabbix/            docker-compose.yml + exported templates / dashboard
screenshots/       S1 ... S10
```

---

## Mission 1: Hire the Butler 🤵

**Goal:** install Jenkins on Linux (apt, systemd) and on Windows (MSI), create the admin user `jubayerdevops-admin`, set the System Message, and connect two agents: `shop` (Linux, SSH) and `accounts-pc` (Windows, inbound).

### 1.1 Jenkins on Linux (apt + systemd)

```bash
# Java 21 - Jenkins is a Java application
sudo apt update
sudo apt install -y fontconfig openjdk-21-jre-headless
java -version

# Add the official Jenkins LTS repository; apt verifies packages with its GPG key
sudo mkdir -p /etc/apt/keyrings
sudo wget -O /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  | sudo tee /etc/apt/sources.list.d/jenkins.list

# Install Jenkins and run it as a systemd service (starts on every boot)
sudo apt update
sudo apt install -y jenkins
sudo systemctl enable --now jenkins
systemctl status jenkins

# Unlock password for the setup wizard
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```

The setup wizard: unlock → **Install suggested plugins** → admin user **`jubayerdevops-admin`** → Jenkins URL `http://192.168.56.10:8080/`.

### 1.2 Jenkins on Windows (MSI)

1. Installed Java 21: `winget install --id EclipseAdoptium.Temurin.21.JDK -e`
2. Ran the official LTS **`jenkins.msi`**:
   - Service logon: **LocalSystem**
   - Port: **8081** (8080 belongs to the Linux controller)
   - Java home: the Temurin JDK 21 folder
3. Verified the service with `Get-Service jenkins` → `Running`.
4. Unlocked it with `C:\ProgramData\Jenkins\.jenkins\secrets\initialAdminPassword` and opened `http://127.0.0.1:8081`.

| | Linux | Windows |
|---|---|---|
| Install method | apt repository + GPG key | MSI installer |
| Service manager | systemd: `systemctl status/enable jenkins` | Windows Services: `Get-Service jenkins` |
| Start on boot | `systemctl enable` | Startup type *Automatic* |
| Data folder | `/var/lib/jenkins` | `C:\ProgramData\Jenkins\.jenkins` |
| Logs | `journalctl -u jenkins` | Event Viewer / `jenkins.err.log` |

### 1.3 Admin user and System Message

- Admin user: **`jubayerdevops-admin`** (full name *Jubayer Hossen*)
- *Manage Jenkins → System → System Message*: **`Fuchka Express CI: run by Jubayer`**

### 1.4 Agent `shop` (Linux, over SSH, label `linux`)

The controller logs in to `shop` with an SSH **key** (never a password), copies `agent.jar` there and runs jobs through it.

```bash
# Dedicated agent user
sudo useradd -m -s /bin/bash shopagent

# Key pair: private key -> Jenkins Credentials, public key -> authorized_keys
sudo ssh-keygen -t ed25519 -N "" -C "jenkins-to-shop" -f /root/jenkins_shop_key
sudo mkdir -p /home/shopagent/.ssh /home/shopagent/jenkins
sudo cp /root/jenkins_shop_key.pub /home/shopagent/.ssh/authorized_keys
sudo chown -R shopagent:shopagent /home/shopagent
sudo chmod 700 /home/shopagent/.ssh
sudo chmod 600 /home/shopagent/.ssh/authorized_keys

# Test: must log in without a password
sudo ssh -i /root/jenkins_shop_key shopagent@192.168.56.10 "whoami && java -version"
```

| Setting | Value |
|---|---|
| Credential | ID `shop-ssh`, *SSH Username with private key*, username `shopagent`. The private key lives only in Jenkins (encrypted), never in this repo |
| Remote root directory | `/home/shopagent/jenkins` |
| Labels | `linux` |
| Launch method | *Launch agents via SSH*, host `192.168.56.10` |
| Host key verification | *Manually trusted key* (remembers the fingerprint on first connect, refuses it if it changes) |

### 1.5 Agent `accounts-pc` (Windows, inbound, label `windows`)

An **inbound** agent connects *to* the controller, so the Windows PC doesn't need an SSH server. The controller's TCP agent port is disabled, so the agent connects over **WebSocket** through the normal web port 8080.

| Setting | Value |
|---|---|
| Remote root directory | `C:\jenkins-agent` |
| Labels | `windows` |
| Launch method | *Launch agent by connecting it to the controller* |

```powershell
mkdir C:\jenkins-agent -Force
cd C:\jenkins-agent
curl.exe -sO http://192.168.56.10:8080/jnlpJars/agent.jar
java -jar agent.jar -url http://192.168.56.10:8080/ -secret <agent-secret> -name accounts-pc -webSocket -workDir "C:\jenkins-agent"
# -> INFO: WebSocket connection open
# -> INFO: Connected
```

> The agent secret works like a password, so it is not shown in this README or in any screenshot.

### 📸 Mission 1 Screenshots

**S1: Jenkins dashboard with the System Message and both agents online**
![S1](screenshots/S1-butler.png)

**Nodes: `shop` (Linux) and `accounts-pc` (Windows 11) online**
![Nodes](screenshots/S1b-nodes.png)

**Admin user `jubayerdevops-admin`**
![Admin user](screenshots/S1c-admin-user.png)

**Jenkins on Windows (MSI) opened in the web console on port 8081**
![Windows Jenkins](screenshots/S1d-windows-jenkins.png)

**Linux Jenkins running as a systemd service (`enabled`, `active (running)`)**
![Linux systemd](screenshots/S1e-linux-systemd.png)

**Windows Jenkins running as a Windows service**
![Windows service](screenshots/S1f-windows-service.png)

---

## Mission 2: Morning Report 🌅
_In progress_

## Mission 3: Two Kitchens 🍳
_In progress_

## Mission 4: Open the Shop 🏪
_In progress_

## Mission 5: Eid Rush 🌙
_In progress_

## Mission 6: The Night Watchman 🔦
_In progress_

## Mission 7: Chaos Night 🐒
_In progress_

## Mission 8: Postmortem 📝
_In progress_
