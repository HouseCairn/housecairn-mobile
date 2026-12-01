# SPDX-License-Identifier: AGPL-3.0-only
"""Run inside the relay by `manage shell` (test_relay/relay_e2e_test.dart): makes every
snapshot 31 days old, then runs the retention of the relay, so that the batches covered by
both snapshots kept are dropped and a pull from before them answers 410. The relay's own
retention, nothing written by hand but the age of the snapshots."""

from datetime import timedelta

from django.utils import timezone
from housecairn_relay import retention
from housecairn_relay.models import Snapshot

Snapshot.objects.update(created_at=timezone.now() - timedelta(days=31))
print("pruned", retention.prune())
