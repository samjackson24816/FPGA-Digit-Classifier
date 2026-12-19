"""Train the model and write the files the FPGA loads into fpga/mem/,
plus test_images.pdf, a picture sheet of 20 test images for checking by eye."""
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np

from glyphs import GLYPHS
from train import get_seed, predict, train

MEM = Path(__file__).parent / "fpga" / "mem"
IMAGES_PER_DIGIT = 2


def to_hex(value, bits):
    value = value % 2**bits             # two's complement: -1 becomes 255 for 8 bits
    digits = bits // 4
    return format(value, f"0{digits}x")


def write_hex(name, values, bits):
    lines = []
    for value in values:
        lines.append(to_hex(value, bits))
    (MEM / name).write_text("\n".join(lines) + "\n")


def pick_images(labels, seed):
    """Random test images, the same number of each digit."""
    random_generator = np.random.default_rng(seed)
    picked = []
    for digit in range(10):
        positions = np.flatnonzero(labels == digit)
        picked.extend(random_generator.choice(positions, size=IMAGES_PER_DIGIT, replace=False))
    return random_generator.permutation(picked)


def glyph_pixels():
    pixels = []
    for picture in GLYPHS:
        for row in picture:
            for character in row:
                pixels.append(1 if character == "#" else 0)
    return pixels


def write_image_sheet(images, labels, guesses):
    """PDF of the test images, each with its true digit and the model's guess (red if wrong)."""
    figure, axes = plt.subplots(4, 5, figsize=(8.5, 8.5))
    for index, ax in enumerate(axes.flat):
        ax.imshow(images[index].reshape(8, 8), cmap="gray", vmin=0, vmax=15)
        correct = guesses[index] == labels[index]
        ax.set_title(f"image {index}\nexpected {labels[index]}\nmodel {guesses[index]}",
                     fontsize=9, color="black" if correct else "red")
        ax.axis("off")
    figure.tight_layout()
    figure.savefig(MEM / "test_images.pdf")


def main():
    seed = get_seed()
    model = train(seed)
    picked = pick_images(model.test_y, seed)
    images = model.test_x[picked]

    MEM.mkdir(exist_ok=True)
    write_hex("weights.hex", model.weights.ravel(), bits=8)   # address = digit*64 + pixel
    write_hex("bias.hex", model.biases, bits=16)              # address = digit
    write_hex("glyphs.hex", glyph_pixels(), bits=4)           # address = digit*64 + pixel
    guesses = predict(model.weights, model.biases, images).argmax(axis=1)   # same math as the FPGA
    write_image_sheet(images, model.test_y[picked], guesses)


if __name__ == "__main__":
    main()
