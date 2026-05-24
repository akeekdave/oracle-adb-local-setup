# Oracle Autonomous Database (ADB) Local Setup

A portable, production-ready Bash script configuration to deploy and manage a local instance of the **Oracle Autonomous Database (ADB-Free 23ai)** container using Docker.

This setup automatically configures persistent storage, patches persistent FUSE volume permissions, handles clean container restarts, and enables the built-in Oracle APEX and REST Data Services (ORDS) engines.

---

## 🚀 Quick Start

### 1. Clone & Configure Environment
Create a file named `.env` in the root directory of this project to securely store your database credentials:

```env
# Oracle Database Credentials
WALLET_PASSWORD=YourSecurePassword123
ADMIN_PASSWORD=YourSecurePassword123
```

### 2. Make the Script Executable
Give the management script execution privileges:
```bash
chmod +x run_adb.sh
```

### 3. Deploy the Database
Run the startup automation script:
```bash
./run_adb.sh
```

---

## 🛠️ Port & Architecture Mapping

Once the startup health checks pass and the console prints `Database is ready for connections!`, the following network layers are mapped to your host:


| Service / Port | Path / Target | Description |
| :--- | :--- | :--- |
| **`https://localhost:8443`** | `/ords/apex` | Built-in Oracle APEX Workspaces |
| **`https://localhost:8443`** | `/ords/sql-developer` | Database Actions (SQL Developer Web) |
| **`1521`** | Database Listener | Primary entry point for OCI Wallets / TLS drivers |
| **`27018`** | MongoDB API | Oracle Database API for MongoDB connections |

> [!IMPORTANT]
> **HTTPS is strictly required.** Accessing web interfaces over standard HTTP (e.g., `http://localhost:8443/ords/apex`) will return corrupted, garbled binary text (`ï¿½ P`). Always prepend **`https://`** in your browser.

---

## ⚙️ Core Technical Script Fixes

This configuration eliminates common Oracle ADB container pitfalls through two engineered script designs:

### 1. Automated Lifecycle Management
The script checks for conflicting container names before execution. If a container named `adb-free` is already active or stopped, it forcefully terminates and prunes it to prevent resource mapping deadlocks.

### 2. Automated FUSE Permission Fix
Oracle ADB internal deployment scripts use **FUSE (Filesystem in Userspace)** to safely pull down and extract database `.pdb` archives. Standard Docker volume mappings cause a crash: 
`PermissionError: [Errno 13] Permission denied: '/u01/data/MYATP.pdb.partial'`.

To resolve this permanently without using unsafe root user overrides (`user: root`), the script:
* Mounts the parent directory `/u01` rather than `/u01/data`.
* Runs a temporary, automated Alpine container task to securely assign ownership of the volume mount block to the internal Oracle Linux ecosystem ID (`54321:54321`) before launching the primary database layer.
