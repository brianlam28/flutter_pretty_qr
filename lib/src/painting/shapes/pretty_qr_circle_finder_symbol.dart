import 'dart:ui';

import 'package:meta/meta.dart';
import 'package:flutter/painting.dart';

import 'package:pretty_qr_code/src/painting/pretty_qr_brush.dart';
import 'package:pretty_qr_code/src/painting/pretty_qr_shape.dart';
import 'package:pretty_qr_code/src/rendering/pretty_qr_painting_context.dart';
import 'package:pretty_qr_code/src/rendering/pretty_qr_render_capabilities.dart';
import 'package:pretty_qr_code/src/painting/extensions/pretty_qr_module_extensions.dart';
import 'package:pretty_qr_code/src/painting/extensions/pretty_qr_rectangle_extensions.dart';

/// A QR Code style with circular finder patterns (3 big ones),
/// square alignment patterns with colored inner, and square data modules.
@sealed
class PrettyQrCircleFinderSymbol implements PrettyQrShape {
  /// The color or brush to use when filling the QR Code modules.
  @nonVirtual
  final Color color;

  /// The color for the inner circle of finder patterns.
  /// If null, uses [color].
  @nonVirtual
  final Color? finderInnerColor;

  /// The color for the inner square of alignment patterns.
  /// If null, uses [color].
  @nonVirtual
  final Color? alignmentInnerColor;

  /// The stroke width ratio for the outer ring of finder patterns.
  /// Value between 0.0 and 1.0, default is 0.14 (approximately 1/7 of pattern size).
  @nonVirtual
  final double finderStrokeWidthRatio;

  /// Scale factor for the finder pattern circles.
  /// Value of 1.0 means original size (7x7 modules).
  /// Value of 1.2 means 20% larger, 1.5 means 50% larger, etc.
  /// Default is 1.0.
  @nonVirtual
  final double finderPatternScale;

  /// Creates a QR Code shape with circular finder patterns.
  @literal
  const PrettyQrCircleFinderSymbol({
    this.color = const Color(0xFF000000),
    this.finderInnerColor,
    this.alignmentInnerColor,
    this.finderStrokeWidthRatio = 0.14,
    this.finderPatternScale = 1.0,
  })  : assert(finderStrokeWidthRatio >= 0.0 && finderStrokeWidthRatio <= 1.0),
        assert(finderPatternScale >= 0.5 && finderPatternScale <= 2.0);

  @override
  void paint(PrettyQrPaintingContext context) {
    final path = Path();
    final matrix = context.matrix;
    final canvasBounds = context.estimatedBounds;
    final moduleDimension = canvasBounds.longestSide / matrix.version.dimension;

    final brush = PrettyQrBrush.from(color);
    final fillPaint = brush.toPaint(
      canvasBounds,
      textDirection: context.textDirection,
    )..style = PaintingStyle.fill;

    // Paint for finder inner circle
    final finderInnerBrush = PrettyQrBrush.from(finderInnerColor ?? color);
    final finderInnerPaint = finderInnerBrush.toPaint(
      canvasBounds,
      textDirection: context.textDirection,
    )..style = PaintingStyle.fill;

    // Paint for alignment inner square
    final alignmentInnerBrush = PrettyQrBrush.from(alignmentInnerColor ?? color);
    final alignmentInnerPaint = alignmentInnerBrush.toPaint(
      canvasBounds,
      textDirection: context.textDirection,
    )..style = PaintingStyle.fill;

    // White paint for the middle ring of finder patterns
    final whitePaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Draw finder patterns as circles (3 big ones)
    // Standard finder pattern ratio is 1:1:3:1:1 (dark:light:dark:light:dark)
    // For 7 modules: outer=1, white=1, center=3, white=1, outer=1
    for (final pattern in matrix.positionDetectionPatterns) {
      final patternRect = pattern.resolveRect(context);
      final center = patternRect.center;
      // Apply scale factor to make circles bigger/smaller
      final outerRadius = (patternRect.width / 2) * finderPatternScale;

      // Calculate dimensions based on 7-module pattern
      // Outer filled circle (entire 7x7 area) - dark
      final outerFilledRadius = outerRadius;

      // Middle white ring (5x5 area) - light
      final middleRadius = outerRadius * 5 / 7;

      // Inner filled circle (3x3 area) - dark/colored
      final innerRadius = outerRadius * 3 / 7;

      // Draw layers from outside to inside:
      // 1. Outer dark filled circle (covers entire finder pattern area)
      context.canvas.drawCircle(center, outerFilledRadius, fillPaint);

      // 2. Middle white filled circle (creates the light ring)
      context.canvas.drawCircle(center, middleRadius, whitePaint);

      // 3. Inner colored filled circle (the center dot)
      context.canvas.drawCircle(center, innerRadius, finderInnerPaint);
    }

    // Draw alignment patterns as squares (small ones)
    for (final pattern in matrix.alignmentPatterns) {
      final patternRect = pattern.resolveRect(context);

      // Outer square (stroke) - 1 module thick
      final outerStrokePaint = brush.toPaint(
        canvasBounds,
        textDirection: context.textDirection,
      );
      outerStrokePaint.style = PaintingStyle.stroke;
      outerStrokePaint.strokeWidth = moduleDimension;

      final outerRect = patternRect.deflate(moduleDimension / 2);
      context.canvas.drawRect(outerRect, outerStrokePaint);

      // Inner filled square (center 1x1 module) with custom color
      final innerRect = Rect.fromCenter(
        center: patternRect.center,
        width: moduleDimension,
        height: moduleDimension,
      );
      context.canvas.drawRect(innerRect, alignmentInnerPaint);
    }

    // Draw data modules as squares (skip finder and alignment pattern modules)
    for (final module in context.matrix) {
      if (!module.isDark) continue;
      if (module.isFinderPattern) continue;
      if (module.isAlignmentPattern) continue;

      final moduleRect = module.resolveRect(context);

      if (PrettyQrRenderCapabilities.needsAvoidComplexPaths) {
        context.canvas.drawRect(moduleRect, fillPaint);
      } else {
        path.addRect(moduleRect);
      }
    }

    context.canvas.drawPath(path, fillPaint);
  }

  @override
  PrettyQrCircleFinderSymbol? lerpFrom(PrettyQrShape? a, double t) {
    if (identical(a, this)) return this;
    if (a == null) return this;
    if (a is! PrettyQrCircleFinderSymbol) return null;

    if (t == 0.0) return a;
    if (t == 1.0) return this;

    return PrettyQrCircleFinderSymbol(
      color: PrettyQrBrush.lerp(a.color, color, t)!,
      finderInnerColor: PrettyQrBrush.lerp(
        a.finderInnerColor ?? a.color,
        finderInnerColor ?? color,
        t,
      ),
      alignmentInnerColor: PrettyQrBrush.lerp(
        a.alignmentInnerColor ?? a.color,
        alignmentInnerColor ?? color,
        t,
      ),
      finderStrokeWidthRatio:
          lerpDouble(a.finderStrokeWidthRatio, finderStrokeWidthRatio, t)!,
      finderPatternScale:
          lerpDouble(a.finderPatternScale, finderPatternScale, t)!,
    );
  }

  @override
  PrettyQrCircleFinderSymbol? lerpTo(PrettyQrShape? b, double t) {
    if (identical(this, b)) return this;
    if (b == null) return this;
    if (b is! PrettyQrCircleFinderSymbol) return null;

    if (t == 0.0) return this;
    if (t == 1.0) return b;

    return PrettyQrCircleFinderSymbol(
      color: PrettyQrBrush.lerp(color, b.color, t)!,
      finderInnerColor: PrettyQrBrush.lerp(
        finderInnerColor ?? color,
        b.finderInnerColor ?? b.color,
        t,
      ),
      alignmentInnerColor: PrettyQrBrush.lerp(
        alignmentInnerColor ?? color,
        b.alignmentInnerColor ?? b.color,
        t,
      ),
      finderStrokeWidthRatio:
          lerpDouble(finderStrokeWidthRatio, b.finderStrokeWidthRatio, t)!,
      finderPatternScale:
          lerpDouble(finderPatternScale, b.finderPatternScale, t)!,
    );
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      color,
      finderInnerColor,
      alignmentInnerColor,
      finderStrokeWidthRatio,
      finderPatternScale,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    if (other.runtimeType != runtimeType) return false;

    return other is PrettyQrCircleFinderSymbol &&
        other.color == color &&
        other.finderInnerColor == finderInnerColor &&
        other.alignmentInnerColor == alignmentInnerColor &&
        other.finderStrokeWidthRatio == finderStrokeWidthRatio &&
        other.finderPatternScale == finderPatternScale;
  }
}

