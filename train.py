"""Train the digit classifier (64 pixels -> 10 digits)."""
from pathlib import Path
from typing import NamedTuple

import numpy as np
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import train_test_split

HERE = Path(__file__).parent


class Model(NamedTuple):
    weights: np.ndarray        # (10, 64)
    biases: np.ndarray         # (10,)
    test_x: np.ndarray
    test_y: np.ndarray


def load_data():
    rows = np.vstack([np.loadtxt(HERE / "data" / name, delimiter=",", dtype=int)
                      for name in ("optdigits.tra", "optdigits.tes")])
    return np.minimum(rows[:, :64], 15), rows[:, 64]      # pixels clipped to 4 bits


def get_seed():
    return int((HERE / "seed.txt").read_text())       # fixes the train/test split


def predict(weights, biases, images):
    return images @ weights.T + biases


def train(seed):
    images, labels = load_data()
    train_x, test_x, train_y, test_y = train_test_split(
        images, labels, test_size=0.2, random_state=seed, stratify=labels)

    fit = LogisticRegression(C=0.05, max_iter=5000).fit(train_x, train_y)

    scale = 127 / np.abs(fit.coef_).max()                 # to 8-bit integers
    weights = np.round(fit.coef_ * scale).astype(int)
    biases = np.round(fit.intercept_ * scale).astype(int)

    return Model(weights, biases, test_x, test_y)


def main():
    model = train(get_seed())
    guesses = predict(model.weights, model.biases, model.test_x).argmax(axis=1)
    print(f"accuracy: {(guesses == model.test_y).mean():.1%}")


if __name__ == "__main__":
    main()
