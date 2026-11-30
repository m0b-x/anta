import 'dart:async';

import 'package:flutter/widgets.dart';

import '../constants/report_metrics.dart';

/// The refold (§4.2, R): while a fold runs over a report already shown,
/// the body keeps it and dims after [ReportMetrics.refoldDimDelay] — a
/// quick fold lands before that and never flickers — absorbing taps while
/// dim, and un-dims at once. The bar and the band are not inside it. Shared
/// by the report page and its detail pages, which dim over the same fold.
class ReportRefoldDim extends StatefulWidget {
  const ReportRefoldDim({
    super.key,
    required this.folding,
    required this.child,
  });

  /// Whether a refold runs over a report already shown.
  final bool folding;
  final Widget child;

  @override
  State<ReportRefoldDim> createState() => _ReportRefoldDimState();
}

class _ReportRefoldDimState extends State<ReportRefoldDim> {
  Timer? _timer;
  bool _dim = false;

  @override
  void initState() {
    super.initState();
    if (widget.folding) _arm();
  }

  @override
  void didUpdateWidget(ReportRefoldDim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.folding && !oldWidget.folding) {
      _arm();
    } else if (!widget.folding) {
      _timer?.cancel();
      _timer = null;
      _dim = false;
    }
  }

  void _arm() {
    _timer?.cancel();
    _timer = Timer(ReportMetrics.refoldDimDelay, () {
      if (mounted) setState(() => _dim = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      absorbing: _dim,
      child: Opacity(
        opacity: _dim ? ReportMetrics.refoldOpacity : 1,
        child: widget.child,
      ),
    );
  }
}
