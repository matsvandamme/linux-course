#!/usr/bin/env python3
"""Generates Content/course.json and docs/CURRICULUM.md from docs/curriculum.yaml.txt
(one line per lesson: level|module|module title|symbol|module summary|slug|title|env|objectives)."""
import collections, json, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
rows = [l.rstrip("\n").split("|") for l in (root / "docs/curriculum.yaml.txt").read_text().splitlines()
        if l.strip() and not l.startswith("#")]
levels, meta = collections.OrderedDict(), {}
for level, module, title, symbol, summary, slug, ltitle, env, objectives in rows:
    if title:
        meta[module] = (title, symbol, summary)
    levels.setdefault(level, collections.OrderedDict()).setdefault(module, []).append((slug, ltitle, env, objectives))

course = {"schemaVersion": 1, "levels": [
    {"id": level, "modules": [{"id": m, "title": meta[m][0], "symbol": meta[m][1], "summary": meta[m][2],
                               "lessons": [l[0] for l in lessons]} for m, lessons in mods.items()]}
    for level, mods in levels.items()]}
(root / "Content/course.json").write_text(json.dumps(course, indent=2, ensure_ascii=False) + "\n")

colour = {"beginner": "green", "intermediate": "blue", "advanced": "orange", "expert": "purple"}
total_modules = sum(len(m) for m in levels.values())
out = [HEADER := f"""# Curriculum

Status: **version 2** (2026-12-18). The user asked for the course to "cover all aspects of Linux, not only the high-level stuff" and "also cover the interface with the hardware", so the approved first version (18 modules, 91 lessons) grew to {total_modules} modules and {len(rows)} lessons. This file is generated from `docs/curriculum.yaml.txt` by `scripts/generate-curriculum.py`, which also writes `Content/course.json`. Edit the source file, never this one.

## Ground rules

- **Distribution**: Ubuntu 24.04 LTS (noble), arm64 on Apple silicon. Commands, flags, paths and output must match the course image (see ARCHITECTURE.md §3).
- **Lessons**: 8–20 minutes each, with at least one state-checked exercise (usually 2–3). Authoring rules are in `docs/AUTHORING.md`.
- **Lesson ids**: `<module>.<slug>`. Lessons listed here but not yet written are *planned*: the app shows only written lessons, and `verify-content --strict` requires all of them.
- **Environment tags**:

  | Tag | Meaning |
  |---|---|
  | `STD` | the standard learner container |
  | `NET` | plus a `peer` container on a private network (SSH, nginx, DNS for `course.test`) |
  | `LIM` | tighter memory, CPU and PID limits |
  | `SYSD` | systemd as PID 1 (needs `CAP_SYS_ADMIN`; the learner consents first) |
  | `CAP:…` | the listed capabilities in a dedicated lab container, after the learner consents |

  Where an environment can't show a topic fully, the lesson says so in a "What this environment can't show" callout and never fakes output.

## Coverage

The outline was checked against:

- LPIC-1 v5.0 (exams 101 and 102);
- the LPIC-2 4.5 topics (capacity planning, kernel, system startup, filesystems and devices, networking, system maintenance, web, DNS, file and mail services, security);
- the LFCS domains (Essential Commands, Operations and Deployment, Users and Groups, Networking, Storage);
- the RHCSA EX200 objective areas.

The hardware interface has its own module: buses, device files, sysfs, interrupts and DMA, udev, drivers and modules, firmware, disks, sensors and power.

**Out of scope**, because a container on Docker Desktop's VM can't demonstrate them honestly; the related lessons explain them and point to further reading:

- LVM and software RAID (need device-mapper and md devices);
- mounting disk images and activating swap (no loop devices or swap control);
- installing GRUB;
- X11, Wayland and desktop environments;
- printing (CUPS);
- NFS and Samba servers (need kernel servers or privileges beyond the labs);
- SELinux enforcement (Ubuntu uses AppArmor, and the VM supports neither for containers);
- configuring real Wi-Fi and Ethernet hardware.

| Level | Colour | Modules | Lessons |
|---|---|---|---|
""".rstrip("\n")]
for level, mods in levels.items():
    out.append(f"| {level.title()} | {colour[level]} | {len(mods)} | {sum(len(l) for l in mods.values())} |")
out.append(f"| **Total** | | **{total_modules}** | **{len(rows)}** |\n")
for level, mods in levels.items():
    out.append(f"---\n\n## {level.title()} ({colour[level]})\n")
    for m, lessons in mods.items():
        out.append(f"### {meta[m][0]} (`{m}`)\n\n{meta[m][2]}\n\n| # | Lesson | Learning objectives | Env |\n|---|---|---|---|")
        for i, (slug, ltitle, env, objectives) in enumerate(lessons, 1):
            out.append(f"| {i} | **{ltitle}** (`{slug}`) | {objectives} | {env} |")
        out.append("")
(root / "docs/CURRICULUM.md").write_text("\n".join(out) + "\n")
print(f"{total_modules} modules, {len(rows)} lessons")
