import 'package:flutter/material.dart';

class ListFeedback extends StatelessWidget {
  const ListFeedback({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
    this.isError = false,
  }) : assert((action == null) == (onAction == null));

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: isError
                    ? colors.errorContainer
                    : colors.primaryContainer,
                foregroundColor: isError
                    ? colors.onErrorContainer
                    : colors.onPrimaryContainer,
                child: Icon(icon, size: 30),
              ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: isError,
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 18),
                FilledButton.tonalIcon(
                  onPressed: onAction,
                  icon: Icon(isError ? Icons.refresh : Icons.add),
                  label: Text(action!, textAlign: TextAlign.center),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Keep the subscription across rebuilds. Key the widget by the active query.
class LiveData<T> extends StatefulWidget {
  const LiveData({
    super.key,
    required this.load,
    this.loading,
    required this.label,
    required this.builder,
  });
  final Widget? loading;
  final Stream<T> Function() load;
  final String label;
  final Widget Function(BuildContext, T) builder;
  @override
  State<LiveData<T>> createState() => _LiveDataState<T>();
}

class _LiveDataState<T> extends State<LiveData<T>> {
  late Stream<T> stream = _load();

  Stream<T> _load() {
    try {
      return widget.load();
    } catch (error, stack) {
      return Stream.error(error, stack);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
    stream: stream,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return widget.loading ??
            Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading ${widget.label}',
              ),
            );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return ListFeedback(
          isError: true,
          icon: Icons.sync_problem_rounded,
          title: 'Could not load ${widget.label}',
          message: 'Try again to refresh the data.',
          action: 'Try again',
          onAction: () => setState(() {
            stream = _load();
          }),
        );
      }
      return widget.builder(context, snapshot.requireData);
    },
  );
}
