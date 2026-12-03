import importlib.util
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("mine_vocabulary", Path(__file__).with_name("mine-vocabulary.py"))
miner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(miner)


class VocabularyMiningTests(unittest.TestCase):
    def test_repeated_distinctive_terms_have_source_references(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "a.org").write_text("* Project\nZorplexCore ZorplexCore\n")
            (root / "b.md").write_text("# Project\nZorplexCore\n")
            rows = miner.mine(root, 10)
            row = next(row for row in rows if row["term"] == "ZorplexCore")
            self.assertEqual(row["count"], 3)
            self.assertEqual(row["documents"], 2)
            self.assertEqual(len(row["sources"]), 2)

    def test_secret_lines_code_fences_and_excluded_documents_are_skipped(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ["a.md", "b.md"]:
                (root / name).write_text("api_key: PrivateZorplex PrivateZorplex\n```\nCodeZorplex CodeZorplex\n```\n")
            (root / "ignored.org").write_text("#+HEX_VOCABULARY: exclude\nIgnoredZorplex IgnoredZorplex\n")
            self.assertEqual(miner.mine(root, 10), [])

    def test_no_candidates_from_only_one_document(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "a.org").write_text("ZorplexCore " * 10)
            self.assertEqual(miner.mine(root, 10), [])


if __name__ == "__main__":
    unittest.main()
