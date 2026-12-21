"""Offline checks for the release gates, with all network and deploy calls substituted."""
import unittest
from unittest.mock import patch, call
import auto_deploy as job


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        for name in ("head", "site", "prepare", "upload", "verify", "run", "save"):
            stub = patch.object(job, name)
            setattr(self, name, stub.start())
            self.addCleanup(stub.stop)
        self.head.return_value = "new"
        self.site.return_value = ("site", "prior")
        self.prepare.return_value = "stage"
        self.upload.side_effect = ["draft", "production"]
        self.save.side_effect = lambda state, phase: state.update(phase=phase)

    def test_every_five_days(self):
        self.assertEqual(job.INTERVAL, 432000)
        with patch.object(job, "STATE") as state:
            state.read_text.return_value = '{"next_check_epoch":432000,"published":"new"}'
            job.check(431999)
            self.head.assert_not_called()
            job.check(432000)
            self.head.assert_called_once()
            self.upload.assert_not_called()

    def test_build_failure(self):
        self.prepare.side_effect = RuntimeError()
        with self.assertRaises(RuntimeError):
            job.release({})
        self.upload.assert_not_called()

    def test_draft_failure(self):
        self.verify.side_effect = RuntimeError()
        with self.assertRaises(RuntimeError):
            job.release({})
        self.upload.assert_called_once_with("stage", "new")

    def test_newer_commit(self):
        self.head.side_effect = ["new", "newer"]
        job.release({})
        self.assertEqual(self.upload.call_count, 1)

    def test_competing_release(self):
        self.site.side_effect = [("site", "prior"), ("site", "other")]
        job.release({})
        self.assertEqual(self.upload.call_count, 1)

    def test_success(self):
        state = {}
        self.site.side_effect = [("site", "prior")] * 2 + [("site", "production")]
        job.release(state)
        self.assertEqual(state["published"], "new")
        self.assertEqual(self.verify.call_args_list,
                         [call("https://draft--astral-sidc.netlify.app"), call("https://astral.sidc.ai")])
        self.assertEqual(self.upload.call_args_list,
                         [call("stage", "new"), call("stage", "new", production=True)])

    def test_failed_live_check_restores_previous_deploy(self):
        self.site.side_effect = ([("site", "prior")] * 2 + [("site", "production")] * 2
                                 + [("site", "prior")])
        self.verify.side_effect = [None, RuntimeError()]
        state = {}
        with self.assertRaises(RuntimeError):
            job.release(state)
        self.assertEqual(state["phase"], "rolled back")
        self.assertEqual(self.run.call_args.args[2], "restoreSiteDeploy")
        self.assertNotIn("published", state)

    def test_do_not_roll_back_someone_elses_deploy(self):
        self.site.side_effect = [("site", "prior")] * 2 + [("site", "production"), ("site", "other")]
        self.verify.side_effect = [None, RuntimeError()]
        with self.assertRaises(RuntimeError):
            job.release({})
        self.run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
