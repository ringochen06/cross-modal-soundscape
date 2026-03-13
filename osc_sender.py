from __future__ import annotations

from dataclasses import dataclass

from pythonosc import udp_client


@dataclass
class OscConfig:
    host: str = "127.0.0.1"
    port: int = 57120  # default SuperCollider language port
    address: str = "/soundscape/select"


class SoundscapeOscSender:
    def __init__(self, config: OscConfig | None = None) -> None:
        self.config = config or OscConfig()
        self.client = udp_client.SimpleUDPClient(self.config.host, self.config.port)

    def send_selection(
        self,
        sample_id: str,
        file_path: str,
        label: str,
        preset_index: int,
        energy: float,
    ) -> None:
        """
        Send selection info to SuperCollider.

        Arguments are kept simple and strongly typed so they are easy to unpack
        in SuperCollider's OSCdef:
          [sample_id, file_path, label, preset_index, energy]
        """
        self.client.send_message(
            self.config.address,
            [
                str(sample_id),
                str(file_path),
                str(label),
                int(preset_index),
                float(energy),
            ],
        )


if __name__ == "__main__":
    # Manual test: python osc_sender.py
    sender = SoundscapeOscSender()
    sender.send_selection(
        sample_id="test_sample",
        file_path="/tmp/test.wav",
        label="test_label",
        preset_index=0,
        energy=0.5,
    )
    print("Sent test OSC message to SuperCollider.")

