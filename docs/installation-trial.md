# Operations bundle installation trial

The trial installed the bundles from the
[successful Verify run](https://github.com/NkToGo/api-compatibility-workbench/actions/runs/48275176807)
for source revision `6721de8c04437d5fa7ca626977aff7d14ceb5d71`. Each download
matched GitHub's artifact digest, and each inner ZIP matched the SHA-256
distributed with it. Both ZIPs were extracted into fresh directories outside
the source checkout and used separate, initially empty state directories.

| Runtime | Workflow artifact ID | Installed ZIP SHA-256 |
| --- | --- | --- |
| Windows 11, Java 21.0.12, PowerShell 7.7.0 | `16271318670` | `60ac015ee6712d059175cd88173fa060b4e04b9bcb0e6eebf8c13867587c37f7` |
| Ubuntu 26.04 on WSL2, Java 21.0.13.1, PowerShell 7.7.1 | `16270824896` | `60b3fe1c898a7bcae6a46c7e86d5309a43e4c203981dd13175a72b6a81cfb716` |

| Check | Observed on both installations |
| --- | --- |
| Metrics and publication dependency scan of empty state | Coverage `ABSENT` |
| Alert check of empty state | `CLEAR` with exit code 0 |
| Alert check after placing a synthetic result marker without a registration | `ATTENTION_REQUIRED` with exit code 3 and `VERIFICATION_REGISTRATION_MISSING`. The marker hash and file inventory were unchanged. |
| Alert check pointing to an absent state directory | `SCAN_FAILED` with exit code 2. The command left the directory absent. |

The Linux permission preflight returned `READY` under the unprivileged
operator account. The standalone PowerShell archive initially failed to start
on the minimal Ubuntu environment. Supplying the host's ICU library resolved
the startup failure. The [bundle installation guide](operations-bundle.md)
links to the PowerShell prerequisites and explains how to retrieve the bundle.

The trial covers credential-free operation reports from a distributed archive.
The [operator runbook](operator-runbook.md) describes the separate source
installation for running migrations, publishing drafts and restoring state.
The [selected installation exercise](milestone-5-status.md#selected-installation-exercise)
records the protected synthetic verification and GitHub handoff. This trial
used synthetic local state and provides no production migration evidence.
