# Security

HELIOS is an experimental single-user local application. Do not expose its HTTP ports to a LAN or the internet. Loopback binding and Host/Origin checks are not authentication; other local processes can access the service. Avoid entering secrets. Voice input is transmitted to local Whisper; speech is generated using the macOS system voice. No claim of a completed security audit is made.

Before release: test malformed requests, cross-origin POST rejection, port collisions, shutdown, microphone permissions, and dependency integrity. Report suspected vulnerabilities privately to the repository owner rather than posting exploit details publicly.
