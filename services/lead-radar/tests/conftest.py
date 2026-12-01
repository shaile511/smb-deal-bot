import sys
from pathlib import Path

# Let tests import lead_radar without installing it.
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

# Never read the developer's real .env during tests. The CLIs and apps call load_dotenv(), which
# walks up to the repo root; on a laptop with real keys that would let a test that clears
# LINEAR_API_KEY or SLACK_WEBHOOK_URL load them back and call the live services.
import dotenv  # noqa: E402

dotenv.load_dotenv = lambda *args, **kwargs: False
