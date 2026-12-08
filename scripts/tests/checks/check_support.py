"""Invariant checks that stay active under Python optimization."""


def require(condition: object, detail: object) -> None:
    if not condition:
        raise RuntimeError(detail)
