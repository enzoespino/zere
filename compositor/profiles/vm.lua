-- Profile for virtual machines (QEMU/virtio-gpu).
return {
  env = {
    -- Software cursor: avoids an invisible or flickering cursor in a VM.
    WLR_NO_HARDWARE_CURSORS = "1",
    AQ_NO_MODIFIERS = "1",
  },
  appearance = {
    -- Lower graphics cost in the VM.
    -- Blur on so the frosted glass is visible in the VM (software rendering: keep it light).
    blur = { enabled = true, size = 8, passes = 2 },
    shadow = { enabled = false },
  },
  animations = { enabled = false },
}
