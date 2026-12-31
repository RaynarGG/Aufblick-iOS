#!/usr/bin/env python3
"""Loads the pictures of the newest [store pictures] commit and puts a caption above each of them.

Usage: scripts/store-screenshots.py DIR              waits for the workflow, then writes DIR/<language>/<size>/<name>.jpg
       scripts/store-screenshots.py DIR --from RAW   the same with pictures that are already in RAW, one folder per iPhone

The captions are in Store/captions.json. The app's picture is only made smaller and gets round corners like the screen of an
iPhone. Needs Pillow and gh.
"""
import argparse
import io
import json
import pathlib
import subprocess
import tempfile
import zipfile

from PIL import Image, ImageCms, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
REPO = "repos/raynargg/aufblick-ios"
# The sky from `HorizonHero`: top, bottom and the color of the text on it.
SKIES = {"day": ("#BFE0F2", "#FBE7D4", "#1C2438"), "night": ("#1C2438", "#3A4763", "#FFFFFF")}
# What App Store Connect takes for iPhones with a medium and a large display.
SIZES = {(1206, 2622), (1320, 2868)}

SRGB = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB"))


def output(*command):
    return subprocess.run(command, check=True, capture_output=True, cwd=ROOT).stdout


def load(target):
    """One folder of pictures for each iPhone."""
    sha = output("git", "log", "-1", "--format=%H", "--fixed-strings", "--grep=[store pictures]").decode().strip()
    runs = json.loads(output("gh", "api", f"{REPO}/actions/runs?head_sha={sha}"))["workflow_runs"]
    run = next(run for run in runs if run["name"] == "Store screenshots")
    subprocess.run(["gh", "run", "watch", str(run["id"]), "-R", REPO.removeprefix("repos/"), "--exit-status"],
                   check=True, stdout=subprocess.DEVNULL)
    for artifact in json.loads(output("gh", "api", f"{REPO}/actions/runs/{run['id']}/artifacts"))["artifacts"]:
        data = output("gh", "api", f"{REPO}/actions/artifacts/{artifact['id']}/zip")
        zipfile.ZipFile(io.BytesIO(data)).extractall(target / artifact["name"])


def in_srgb(picture):
    """The simulator saves the colors of its display, and the JPEG would show others without this."""
    profile = picture.info.get("icc_profile")
    picture = picture.convert("RGB")
    if not profile:
        return picture
    return ImageCms.profileToProfile(picture, ImageCms.ImageCmsProfile(io.BytesIO(profile)), SRGB)


def with_caption(picture, caption, sky):
    width, height = picture.size
    top, bottom, ink = SKIES[sky]
    # A gradient of one pixel's width, stretched.
    ramp = Image.linear_gradient("L").resize((width, height))
    page = Image.composite(Image.new("RGB", (width, height), bottom), Image.new("RGB", (width, height), top), ramp)

    font = ImageFont.truetype(ROOT / "Store/Nunito.ttf", round(width * 0.092))
    font.set_variation_by_axes([800])
    draw = ImageDraw.Draw(page)
    box = draw.multiline_textbbox((width / 2, 0), caption, font=font, anchor="ma", align="center", spacing=width * 0.012)
    if box[0] < width * 0.05 or box[2] > width * 0.95:
        raise SystemExit(f"Too wide: {caption!r}")
    text_top, text_space = round(height * 0.035), round(height * 0.125)
    draw.multiline_text((width / 2, text_top + (text_space - box[3] + box[1]) / 2 - box[1]), caption, font=font, fill=ink,
                        anchor="ma", align="center", spacing=width * 0.012)

    screen_top = text_top + text_space + round(height * 0.02)
    scale = (height - screen_top - height * 0.03) / height
    screen = picture.resize((round(width * scale), round(height * scale)), Image.Resampling.LANCZOS)
    # Drawn four times as large, so the corners are smooth.
    mask = Image.new("L", (screen.width * 4, screen.height * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius=mask.width * 0.13, fill=255)
    mask = mask.resize(screen.size, Image.Resampling.LANCZOS)
    left = (width - screen.width) // 2
    # A thin edge, or a white screen would melt into the light sky.
    edge = round(width * 0.006)
    frame = Image.new("L", (width, height), 0)
    grown = mask.resize((screen.width + 2 * edge, screen.height + 2 * edge), Image.Resampling.LANCZOS)
    frame.paste(grown, (left - edge, screen_top - edge))
    page.paste(Image.new("RGB", (width, height), "#1F1D1B" if sky == "day" else "#F4EBDD"), mask=frame)
    page.paste(screen, (left, screen_top), mask)
    return page


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("target", type=pathlib.Path)
    parser.add_argument("--from", dest="raw", type=pathlib.Path)
    arguments = parser.parse_args()
    captions = json.loads((ROOT / "Store/captions.json").read_text())
    with tempfile.TemporaryDirectory() as temporary:
        raw = arguments.raw or pathlib.Path(temporary)
        if not arguments.raw:
            load(raw)
        folders = [folder for folder in sorted(raw.iterdir()) if folder.is_dir()]
        if len(folders) != len(SIZES):
            raise SystemExit(f"Expected {len(SIZES)} iPhones, found {len(folders)}")
        for folder in folders:
            for name, caption in captions.items():
                for language in ("de", "en"):
                    picture = Image.open(folder / f"{language}-{name}.png")
                    if picture.size not in SIZES:
                        raise SystemExit(f"{folder.name} {language}-{name}: {picture.size} is no size for the store")
                    page = with_caption(in_srgb(picture), caption[language], caption["sky"])
                    path = arguments.target / language / f"{page.width}x{page.height}" / f"{name}.jpg"
                    path.parent.mkdir(parents=True, exist_ok=True)
                    # Apple takes no transparency, which a JPEG can't have anyway.
                    page.save(path, quality=92, subsampling=0, optimize=True, icc_profile=SRGB.tobytes())
                    print(path, f"{path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
