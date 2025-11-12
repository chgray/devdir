# Utility Service Specification

## Overview

This specification defines the architecture and deployment model for UTILITY_SERVICE instances. The system uses Docker Compose with service profiles to manage multiple utility containers as a cohesive service stack.

Services are launched via the `Launch.sh` script, which orchestrates Docker Compose operations with profile-based service selection. This allows flexible deployment of any combination of utility services from a single compose file.


## Required Files

1. `./Services` directory
2. `./Services/<UTILITY_SERVICE_NAME>/Dockerfile.<UTILITY_SERVICE_NAME>`
3. `./Services/<UTILITY_SERVICE_NAME>/UtilityConfig.<UTILITY_SERVICE_NAME>.json`


