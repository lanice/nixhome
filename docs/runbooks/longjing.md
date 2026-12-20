# longjing runbook

2026-12-20: Firmware took 69s (normally 10s); ThinkPad Thunderbolt 3 Dock supplied power only. `0000:00:0d.2` timed out (`failed to allocate host router`, error -110).
`echo 0000:00:0d.2 | sudo tee /sys/bus/pci/drivers/thunderbolt/bind` restored USB and display without rebooting or moving the cable.
