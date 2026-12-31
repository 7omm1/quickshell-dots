import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from lyrics_sync import adapt, anchors_for, select_stream


class Karaoke(unittest.TestCase):
    def test_repeated_chorus_and_drift(self):
        lines = [{"time": i * 10, "text": t} for i, t in enumerate(
            ["come back home", "missing verse", "here we are", "come back home"])]
        words = [{"start": t + k / 3, "token": w}
                 for t, i in [(5, 0), (27, 2), (43, 3)]
                 for k, w in enumerate(lines[i]["text"].split())]
        anchors = anchors_for(lines, words, str.lower)
        self.assertEqual(anchors, [(0, 5), (2, 27), (3, 43)])
        self.assertTrue(adapt(lines, anchors))
        self.assertEqual([l["time"] for l in lines], [5, 16, 27, 43])

    def test_keep_unreliable_lyrics_unchanged(self):
        lines = [{"time": t} for t in [0, 2, 4, 6]]
        for anchors in ([], [(1, 9)], [(2, 1), (3, 2)]):
            self.assertFalse(adapt(lines, anchors))
            self.assertEqual([l["time"] for l in lines], [0, 2, 4, 6])

    def test_stream_isolation(self):
        stream = {"properties": {"application.process.binary": "spotify"}, "corked": False}
        self.assertIs(select_stream([stream], "Spotify.desktop"), stream)
        for streams in ([], [stream, stream], [dict(stream, corked=True)]):
            with self.assertRaises(ValueError):
                select_stream(streams, "spotify")
        with self.assertRaises(ValueError):
            select_stream([stream], "firefox")


if __name__ == "__main__":
    unittest.main()
