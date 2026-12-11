"""Deterministic pairwise coverage for declared component property axes."""
from itertools import combinations, product
import random


def validate(axes):
    size = 1
    for name, domain in axes.items():
        if not domain or any(not isinstance(value,(bool,int,float,str)) for value in domain):
            raise ValueError(f"{name}: property axes must have nonempty scalar domains")
        size *= len(domain)
    if size > 20000:
        raise ValueError("Too many independent combinations; split into stories or correlated presets")
    return size


def exhaustive(axes):
    validate(axes)
    names = list(axes)
    return [dict(zip(names,row)) for row in product(*(axes[name] for name in names))]


def pairwise(axes, seed=0):
    validate(axes)
    names = list(axes)
    if not names:
        return [{}]
    candidates = list(product(*(axes[name] for name in names)))
    pairs = list(combinations(range(len(names)), 2))
    def coverage(row):
        return {(i, row[i], j, row[j]) for i, j in pairs} if pairs else {(0, row[0], 0, row[0])}
    rng = random.Random(seed)
    rng.shuffle(candidates)
    covers = [coverage(row) for row in candidates]
    uncovered = set().union(*covers)
    result = []
    while uncovered:
        index = max(range(len(candidates)), key=lambda i: len(covers[i] & uncovered))
        result.append(dict(zip(names, candidates[index])))
        uncovered -= covers[index]
    return result
