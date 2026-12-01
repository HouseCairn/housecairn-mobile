# SPDX-License-Identifier: AGPL-3.0-only
"""Run inside the relay by `manage shell` (test_relay/relay_e2e_test.dart): makes every
blob 8 days old, so that a phone's sweep of the orphan blobs (docs/protocol.md section 2.9,
older than 7 days and referenced by no row) has one to delete. Only the age changes."""

from datetime import timedelta

from django.utils import timezone
from housecairn_relay.models import Blob

print("aged", Blob.objects.update(created_at=timezone.now() - timedelta(days=8)))
