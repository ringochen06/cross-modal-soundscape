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
        contrast: float,
        edge_density: float,
        bright_q1: float,
        bright_q2: float,
        bright_q3: float,
        bright_q4: float,
        saturation: float,
        color_warmth: float,
    ) -> None:
        """
        Message layout in SuperCollider OSCdef:
        [sample_id, file_path, label, preset_index, energy,
         contrast, edge_density, bright_q1..bright_q4, saturation, color_warmth]
        """
        self.client.send_message(
            self.config.address,
            [
                str(sample_id),
                str(file_path),
                str(label),
                int(preset_index),
                float(energy),
                float(contrast),
                float(edge_density),
                float(bright_q1),
                float(bright_q2),
                float(bright_q3),
                float(bright_q4),
                float(saturation),
                float(color_warmth),
            ],
        )


if __name__ == "__main__":
    sender = SoundscapeOscSender()
    sender.send_selection(
        sample_id="test_sample",
        file_path="/tmp/test.wav",
        label="test_label",
        preset_index=0,
        energy=0.5,
        contrast=0.4,
        edge_density=0.3,
        bright_q1=0.5,
        bright_q2=0.7,
        bright_q3=0.4,
        bright_q4=0.6,
        saturation=0.5,
        color_warmth=0.5,
    )
    print("Sent test OSC message to SuperCollider.")

