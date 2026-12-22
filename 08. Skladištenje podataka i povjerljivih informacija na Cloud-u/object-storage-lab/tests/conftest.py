"""Every test starts without cloud settings from the laptop's environment."""
import pytest

import main


@pytest.fixture(autouse=True)
def clean_environment(monkeypatch):
    for name in ("APP_MESSAGE", "GCS_BUCKET"):
        monkeypatch.delenv(name, raising=False)
    main.message.cache_clear()
    yield
    main.message.cache_clear()
