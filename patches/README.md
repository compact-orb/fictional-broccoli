# PS4 Driver Patches

- `libdrm/libdrm.patch`, `mesa/ps4-mesa.patch`, `mesa/ps4-vertex-fetch.patch`:
  ported from
  [DionKill/ps4-video-archlinux](https://github.com/DionKill/ps4-video-archlinux)
  (patched sources: MIT).
- `mesa/0002-radv-ps4-no-hiz.patch`, `mesa/0003-aco-ps4-no-flat-global.patch`,
  `mesa/0004-gladius-4se-ia-multi-vgt-param.patch`: from
  [blue0x1/ps4-multiboot](https://github.com/blue0x1/ps4-multiboot) (GPL-2.0;
  patched Mesa sources: MIT).
- `mesa/0005-radv-ps4-no-compute-queue.patch`: disables RADV async compute
  queues (`comp_1.x.y`) on Liverpool/Gladius to prevent GPU hangs under
  DXVK/Vulkan.
