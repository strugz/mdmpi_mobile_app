import 'package:flutter/material.dart';
import 'package:mdmpi_mobile_app/base/utils/android_sdk.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/base/utils/update_check.dart';

/// "A new version is available": pops the [ReleaseBuild] to open, or null
/// for Later. Starts on the build question when this phone has no build yet
/// (no saved choice and the Android version could not be read).
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.release,
    required this.runningVersion,
    required this.sdkInt,
    required this.build,
  });

  final AppRelease release;
  final String runningVersion;
  final int? sdkInt;

  /// The build this phone follows, or null when it is not known.
  final ReleaseBuild? build;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  late bool _asking = widget.build == null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final build = widget.build;
    final sdk = widget.sdkInt;
    return _DialogFrame(
      title: 'Update available',
      children: _asking
          ? [
              Text(
                  'MDMPI App ${widget.release.version} is available. '
                  'You have ${widget.runningVersion}.',
                  style: theme.textTheme.bodyMedium),
              const SizedBox(height: BSizes.md),
              _BuildQuestion(
                sdkInt: sdk,
                onPicked: (b) => Navigator.of(context).pop(b),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('update-later'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Later'),
                ),
              ),
            ]
          : [
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'MDMPI App '),
                  TextSpan(
                      text: widget.release.version,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(
                      text: ' is available. '
                          'You have ${widget.runningVersion}.'),
                ]),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: BSizes.md),
              Container(
                key: const ValueKey('update-recommended'),
                padding: const EdgeInsets.all(BSizes.md - 2),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        sdk == null
                            ? 'For this phone'
                            : 'Recommended for your phone '
                                '(${BAndroidSdk.label(sdk)})',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Text(build!.label,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: BSizes.md),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: BSizes.sm,
                runSpacing: BSizes.xs,
                children: [
                  TextButton(
                    key: const ValueKey('update-later'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Later'),
                  ),
                  TextButton(
                    key: const ValueKey('update-choose'),
                    onPressed: () => setState(() => _asking = true),
                    child: const Text('Choose another build'),
                  ),
                  FilledButton(
                    key: const ValueKey('update-open'),
                    onPressed: () => Navigator.of(context).pop(build),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(112, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Update'),
                  ),
                ],
              ),
            ],
    );
  }
}

/// Settings → About → Change: just the build question. Pops the answer, or
/// null when closed.
class BuildQuestionDialog extends StatelessWidget {
  const BuildQuestionDialog({super.key, required this.sdkInt});

  final int? sdkInt;

  @override
  Widget build(BuildContext context) => _DialogFrame(
        title: 'Which build fits this phone?',
        children: [
          _BuildQuestion(
            sdkInt: sdkInt,
            onPicked: (b) => Navigator.of(context).pop(b),
          ),
        ],
      );
}

/// "Is your phone Android 12 or newer?" Yes → regular, No → SMS, Not sure →
/// the build its Android version calls for (regular when unknown).
class _BuildQuestion extends StatelessWidget {
  const _BuildQuestion({required this.sdkInt, required this.onPicked});

  final int? sdkInt;
  final ValueChanged<ReleaseBuild> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sdk = sdkInt;
    final unsure = ReleaseBuild.recommendedFor(sdk) ?? ReleaseBuild.regular;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Is your phone Android 12 or newer?',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
        if (sdk != null)
          Padding(
            padding: const EdgeInsets.only(top: BSizes.xs),
            child: Text('This phone reports ${BAndroidSdk.label(sdk)}.',
                key: const ValueKey('update-sdk-note'),
                style: theme.textTheme.bodySmall),
          ),
        const SizedBox(height: BSizes.sm),
        OutlinedButton(
          key: const ValueKey('update-pick-regular'),
          onPressed: () => onPicked(ReleaseBuild.regular),
          child: const Text('Yes, newer phone'),
        ),
        const SizedBox(height: BSizes.xs),
        OutlinedButton(
          key: const ValueKey('update-pick-sms'),
          onPressed: () => onPicked(ReleaseBuild.sms),
          child: const Text('No, Android 11 or older'),
        ),
        const SizedBox(height: BSizes.xs),
        TextButton(
          key: const ValueKey('update-pick-unsure'),
          onPressed: () => onPicked(unsure),
          child: const Text("I'm not sure"),
        ),
      ],
    );
  }
}

class _DialogFrame extends StatelessWidget {
  const _DialogFrame({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
          horizontal: BSizes.lg, vertical: BSizes.defaultSpace),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              BSizes.lg, BSizes.lg, BSizes.lg, BSizes.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: BSizes.md),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
