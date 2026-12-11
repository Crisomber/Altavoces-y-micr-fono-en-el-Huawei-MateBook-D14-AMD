# Speakers & mic for the Huawei MateBook D14 AMD (NBM-WXX9)

Fixes missing speaker/headphone/microphone audio on the **Huawei MateBook D14 AMD**
(board `NBM-WXX9`, BIOS product version `M1010`) on Linux. Packaged as a **DKMS**
module so it survives kernel upgrades.

## The problem

```
aplay -l    # only lists an HDMI device, no speakers/headphones
arecord -l  # only lists a DMIC (digital mic) capture device
```

The laptop has an **Everest ES8336** audio codec, correctly exposed by the BIOS
over ACPI (`ESSX8336`) and connected to AMD's ACP3x audio coprocessor. The
in-tree Linux driver for exactly this chip (`acp3x-es83xx`) already exists and
already detects the codec — but before it registers the sound card it checks
the motherboard's DMI strings (vendor + product name + product version)
against a short allow-list. Several sibling Huawei boards are already on that
list (`KLVL-WXXW`, `KLVL-WXX9`, `BOM-WXX9`, `HVY-WXX9`), **`NBM-WXX9` is not**,
so the driver silently refuses to register the analog audio path and you're
left with HDMI + a digital mic only.

This is not a missing-firmware or missing-driver problem — it's one missing
entry in two small lookup tables.

## Does this apply to you?

```sh
cat /sys/class/dmi/id/board_vendor      # HUAWEI
cat /sys/class/dmi/id/product_name      # NBM-WXX9
cat /sys/class/dmi/id/product_version   # M1010
ls /sys/bus/acpi/devices/ | grep ESSX8336   # codec declared by the BIOS
lspci -nn | grep 1022:15e2                  # AMD Audio Coprocessor (ACP 3.x)
aplay -l                                    # only HDMI listed -> you have this problem
```

If the first three match and `aplay -l` shows no analog card, this is for you.
(Other AMD Renoir/Lucienne/Cezanne laptops with the same ES8336 codec but a
*different* unlisted board string hit the exact same wall — see
[Adapting this to another board](#adapting-this-to-another-board) below.)

## What this does

Rebuilds two upstream kernel modules from the exact source shipped with your
running kernel, with one small addition to each:

| Module | File | Change |
|---|---|---|
| `snd-acp-config` | `sound/soc/amd/acp-config.c` | Adds a `HUAWEI` / `NBM-WXX9` / `M1010` entry to `config_table[]`, flagged `FLAG_AMD_LEGACY` |
| `snd-acp-legacy-mach` | `sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c` | Adds the same DMI match to `acp3x_es83xx_dmi_table[]`, with quirks `ES83XX_ENABLE_DMIC \| ES83XX_48_MHZ_MCLK` |

Both quirks were verified by ear on real hardware: `ES83XX_ENABLE_DMIC` turns
on the internal digital mic, `ES83XX_48_MHZ_MCLK` is the correct codec clock
for this board (the alternate 12.288 MHz clock produces audibly wrong-pitched,
distorted sound — see the troubleshooting section if that happens to you).

DKMS installs the rebuilt `.ko` files under
`/lib/modules/<kernel>/updates/dkms/`, a path the kernel loads with priority
over the stock in-tree modules. **Nothing in your kernel package is modified,
replaced, or deleted** — DKMS archives the original modules automatically and
restores them if you uninstall.

## Install

Requires kernel headers matching your *exact running kernel* (not just
"the latest available") and `dkms`.

```sh
git clone https://github.com/Crisomber/Altavoces-y-micr-fono-en-el-Huawei-MateBook-D14-AMD.git
cd Altavoces-y-micr-fono-en-el-Huawei-MateBook-D14-AMD
sudo ./install.sh
sudo reboot
```

If `install.sh` stops because `/lib/modules/$(uname -r)/build` doesn't exist,
your distro's package index has already moved on to a newer kernel than the
one you're running. Install the headers package pinned to your exact running
version instead of the generic `linux-headers` metapackage — on Debian/Kali
that usually means grabbing the matching `.deb` straight from the pool
(`https://http.kali.org/kali/pool/main/l/linux/` or your distro's equivalent),
since rolling-release indexes don't keep old versions around for long.

### Uninstall

```sh
sudo ./uninstall.sh
sudo reboot
```

### Keeping it working across future kernel updates

Install the generic headers metapackage once so every future kernel update
pulls its matching headers automatically, which is what lets DKMS rebuild
this module on its own:

```sh
sudo apt install linux-headers-amd64   # Debian/Kali/Ubuntu
```

## Troubleshooting

**Distorted / noisy / wrong-pitch audio** means the MCLK quirk doesn't match
your unit. Edit the `.driver_data` line in
`module/sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.c` for the `NBM-WXX9`
entry, drop `ES83XX_48_MHZ_MCLK`, leaving only `ES83XX_ENABLE_DMIC`, then:

```sh
sudo ./install.sh
```

**No microphone**, speakers otherwise fine: try the opposite, add
`ES83XX_ENABLE_DMIC` back if it was removed, or check
`wpctl status` / `pactl list sources` to make sure PipeWire picked the right
input (the codec mic and the DMIC show up as two separate sources).

## Adapting this to another board

If `lspci` shows the same `1022:15e2` Audio Coprocessor and
`/sys/bus/acpi/devices/` shows `ESSX8336` but your
`product_name`/`product_version` differ from `NBM-WXX9`/`M1010`, copy the
pattern already used by the five existing entries (four upstream, one added
here) in both `acp-config.c` and `acp3x-es83xx.c`: duplicate the `NBM-WXX9`
block, swap in your own `DMI_PRODUCT_NAME`/`DMI_PRODUCT_VERSION`, and try
first without `ES83XX_48_MHZ_MCLK` — add it back only if audio sounds
distorted.

## Why this isn't needed upstream (yet)

The in-tree driver already supports this exact hardware family; it's simply
conservative about which boards it auto-enables, since the ES8336's
speaker/headphone switching GPIOs are wired with different polarity across
OEM SKUs and misdetecting one risks driving both outputs at once. There's an
ongoing upstream patch series ("ASoC: amd: acp: Add sound support for a line
of HUAWEI laptops", Marian Postevca, on the ALSA/kernel mailing lists) adding
official support for this board family. If `NBM-WXX9` lands there, this
package becomes unnecessary — uninstall it with `sudo ./uninstall.sh`.

## License

The two patched kernel source files keep their original upstream copyright
and SPDX license headers (`GPL-2.0-only OR BSD-3-Clause`, `GPL-2.0+`) — only
one DMI table entry was added to each, nothing else was changed. The
packaging in this repository (install/uninstall scripts, this README) is
licensed under the [GPL-2.0-or-later](LICENSE).
