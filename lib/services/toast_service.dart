
import 'dart:async';

import 'package:material_ui/material_ui.dart';

class ToastService {
  static void showSuccess(BuildContext context, String message) {
    _showToast(context, message, Icons.check_circle, Colors.green);
  }

  static void showError(BuildContext context, String message) {
    _showToast(context, message, Icons.error, Colors.red);
  }

  static void showWarning(BuildContext context, String message) {
    _showToast(context, message, Icons.warning, Colors.orange);
  }

  static void showInfo(BuildContext context, String message) {
    _showToast(context, message, Icons.info, Colors.blue);
  }

  static void _showToast(
    BuildContext context,
    String message,
    IconData icon,
    Color color,
  ) {
    _insertToast(
      context: context,
      duration: const Duration(seconds: 3),
      builder: (entry, dismiss) => _ToastContent(
        message: message,
        icon: icon,
        color: color,
        onDismiss: dismiss,
      ),
    );
  }

  static void showSuccessWithAction({
    required BuildContext context,
    required String message,
    required String actionText,
    required VoidCallback onAction,
  }) {
    _showToastWithAction(
      context,
      message,
      Icons.check_circle,
      Colors.green,
      actionText,
      onAction,
    );
  }

  static void showErrorWithAction({
    required BuildContext context,
    required String message,
    required String actionText,
    required VoidCallback onAction,
  }) {
    _showToastWithAction(
      context,
      message,
      Icons.error,
      Colors.red,
      actionText,
      onAction,
    );
  }

  static void _showToastWithAction(
    BuildContext context,
    String message,
    IconData icon,
    Color color,
    String actionText,
    VoidCallback onAction,
  ) {
    _insertToast(
      context: context,
      duration: const Duration(seconds: 5),
      builder: (entry, dismiss) => _ToastWithActionContent(
        message: message,
        icon: icon,
        color: color,
        actionText: actionText,
        onAction: onAction,
        onDismiss: dismiss,
      ),
    );
  }

  static void _insertToast({
    required BuildContext context,
    required Duration duration,
    required Widget Function(
      OverlayEntry entry,
      VoidCallback dismiss,
    ) builder,
  }) {
    final overlay = Overlay.maybeOf(context);

    if (overlay == null || !overlay.mounted) return;

    late OverlayEntry entry;

    Timer? timer;
    bool removed = false;
    bool dismissing = false;

    void removeEntry() {
      if (removed) return;

      removed = true;
      timer?.cancel();

      if (entry.mounted) {
        entry.remove();
        entry.dispose();
      }
    }

    void dismiss() {
      if (removed || dismissing) return;

      dismissing = true;
      timer?.cancel();

      removeEntry();
    }

    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 20,
        left: 20,
        right: 20,
        child: Material(
          color: Colors.transparent,
          child: builder(entry, dismiss),
        ),
      ),
    );

    overlay.insert(entry);

    timer = Timer(duration, removeEntry);
  }
}

class _ToastContent extends StatefulWidget {
  final String message;
  final IconData icon;
  final Color color;
  final VoidCallback onDismiss;

  const _ToastContent({
    required this.message,
    required this.icon,
    required this.color,
    required this.onDismiss,
  });

  @override
  State<_ToastContent> createState() => _ToastContentState();
}

class _ToastContentState extends State<_ToastContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  bool _dismissing = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (_dismissing) return;

    _dismissing = true;

    _controller.reverse().then((_) {
      widget.onDismiss();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Dismissible(
          key: UniqueKey(),
          direction: DismissDirection.up,
          onDismissed: (_) => _dismiss(),
          child: Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.2),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.icon,
                    color: widget.color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.message,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                    size: 18,
                  ),
                  onPressed: _dismiss,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastWithActionContent extends StatefulWidget {
  final String message;
  final IconData icon;
  final Color color;
  final String actionText;
  final VoidCallback onAction;
  final VoidCallback onDismiss;

  const _ToastWithActionContent({
    required this.message,
    required this.icon,
    required this.color,
    required this.actionText,
    required this.onAction,
    required this.onDismiss,
  });

  @override
  State<_ToastWithActionContent> createState() =>
      _ToastWithActionContentState();
}

class _ToastWithActionContentState
    extends State<_ToastWithActionContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  bool _dismissing = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (_dismissing) return;

    _dismissing = true;

    _controller.reverse().then((_) {
      widget.onDismiss();
    });
  }

  void _handleAction() {
    if (_dismissing) return;

    _dismiss();
    widget.onAction();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Dismissible(
          key: UniqueKey(),
          direction: DismissDirection.up,
          onDismissed: (_) => _dismiss(),
          child: Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.2),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.icon,
                    color: widget.color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.message,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _handleAction,
                  style: TextButton.styleFrom(
                    foregroundColor: widget.color,
                  ),
                  child: Text(
                    widget.actionText,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                    size: 18,
                  ),
                  onPressed: _dismiss,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
