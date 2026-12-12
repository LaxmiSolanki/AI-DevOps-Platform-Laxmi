
from app.main import app


def test_health():
    client = app.test_client()

    response = client.get("/health")

    # Intentional failure for M3.7 pipeline failure handling verification
    assert response.status_code == 500
