// SPDX-License-Identifier: AGPL-3.0-only

package io.flutter.plugins.inapppurchase;

import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;

/**
 * Stands in for the plugin of the same name in the {@code foss} build
 * (docs/adr/0006-subscription.md).
 *
 * {@code in_app_purchase_android} brings Google Play Billing, and the
 * {@code foss} build holds no code of Google (docs/adr/0019-wake-up-push.md;
 * the CI proves it from the APK). The build file leaves the plugin out of
 * that flavor's classpath; the generated plugin registrant still names this
 * class, so a class of the same name, doing nothing, is here. The app never
 * asks the store in this build ({@code systemStoreBilling} gives none), so
 * nothing calls it.
 */
public class InAppPurchasePlugin implements FlutterPlugin {
  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {}

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {}
}
