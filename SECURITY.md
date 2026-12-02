# Security

HELIOS is an experimental single-user local application. Do not expose its HTTP ports to a LAN or the internet. Loopback binding and Host/Origin checks are not authentication; other local processes can access the service. Avoid entering secrets. Voice input is transmitted to local Whisper; speech is generated using the macOS system voice. No claim of a completed security audit is made.

Basic security checks have been reported complete by the owner. Independent security validation and exact dependency integrity verification remain outstanding. Report suspected vulnerabilities privately to the repository owner rather than posting exploit details publicly.
