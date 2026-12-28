import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Kamera adegan balok: memutar dunia ([yaw]), menengok dari atas ([pitch]),
/// lalu memproyeksikan dengan perspektif ke kanvas.
///
/// Sumbu dunia: x ke kanan, y menjauh dari penonton, z ke atas. Satu unit
/// sama dengan satu petak kalender.
@immutable
class BlockCamera {
  BlockCamera({
    required this.yaw,
    required this.pitch,
    required this.scale,
    required this.center,
    this.distance = 17,
  })  : _cosYaw = math.cos(yaw),
        _sinYaw = math.sin(yaw),
        _cosPitch = math.cos(pitch),
        _sinPitch = math.sin(pitch);

  final double yaw;
  final double pitch;
  final double scale;
  final Offset center;

  /// Jarak kamera ke pusat adegan; makin kecil makin kuat perspektifnya.
  final double distance;

  final double _cosYaw;
  final double _sinYaw;
  final double _cosPitch;
  final double _sinPitch;

  /// Arah menuju cahaya dalam ruang pandang (kiri atas depan). Cahaya ikut
  /// penonton, sehingga sisi balok berganti terang saat adegan diputar.
  static const double _lightX = -0.62;
  static const double _lightY = -0.42;
  static const double _lightZ = 1.15;

  Offset project(double x, double y, double z) {
    final vx = x * _cosYaw - y * _sinYaw;
    final vy = x * _sinYaw + y * _cosYaw;
    final w = 1 + (vy * _cosPitch - z * _sinPitch) / distance;
    return Offset(
      center.dx + scale * vx / w,
      center.dy - scale * (vy * _sinPitch + z * _cosPitch) / w,
    );
  }

  /// Kedalaman di lantai; makin besar makin jauh dari penonton.
  double depthOf(double x, double y) => x * _sinYaw + y * _cosYaw;

  /// Apakah bidang tegak dengan normal ([nx], [ny]) di titik tersebut
  /// menghadap kamera.
  bool facesCamera(double nx, double ny, double x, double y) {
    final vnx = nx * _cosYaw - ny * _sinYaw;
    final vny = nx * _sinYaw + ny * _cosYaw;
    final vx = x * _cosYaw - y * _sinYaw;
    final vy = x * _sinYaw + y * _cosYaw;
    return vnx * -vx + vny * (-distance * _cosPitch - vy) > 0;
  }

  /// Seberapa gelap bidang tegak dengan normal ([nx], [ny]): 0 terang, 1 gelap.
  double shadeOf(double nx, double ny) {
    final vnx = nx * _cosYaw - ny * _sinYaw;
    final vny = nx * _sinYaw + ny * _cosYaw;
    final light = (vnx * _lightX + vny * _lightY) / 0.749;
    return (1 - light) / 2;
  }

  /// Geseran bayangan di lantai untuk benda setinggi 1 unit.
  Offset get shadowPerUnit {
    const vx = -_lightX / _lightZ;
    const vy = -_lightY / _lightZ;
    // Dikembalikan dari ruang pandang ke ruang dunia (rotasi balik).
    return Offset(vx * _cosYaw + vy * _sinYaw, -vx * _sinYaw + vy * _cosYaw);
  }

  /// Matriks untuk menggambar teks atau ikon langsung di bidang datar
  /// setinggi [z]. Koordinat kanvas (u, v) menjadi (x, -y) di dunia, sehingga
  /// tulisan terbaca dari sisi penonton.
  Matrix4 planeMatrix(double z) {
    final wu = _sinYaw * _cosPitch / distance;
    final wv = -_cosYaw * _cosPitch / distance;
    final w1 = 1 - z * _sinPitch / distance;
    return Matrix4(
      scale * _cosYaw + center.dx * wu,
      -scale * _sinYaw * _sinPitch + center.dy * wu,
      0,
      wu,
      //
      scale * _sinYaw + center.dx * wv,
      scale * _cosYaw * _sinPitch + center.dy * wv,
      0,
      wv,
      //
      0,
      0,
      1,
      0,
      //
      center.dx * w1,
      -scale * z * _cosPitch + center.dy * w1,
      0,
      w1,
    );
  }
}

/// Satu balok dengan sudut tumpul. ([x], [y]) adalah titik tengah alasnya.
@immutable
class BlockBox {
  const BlockBox({
    required this.x,
    required this.y,
    required this.width,
    required this.depth,
    required this.height,
    required this.color,
    this.z = 0,
    this.radius = 0.12,
    this.edge,
  });

  final double x;
  final double y;

  /// Tinggi alas balok dari lantai.
  final double z;
  final double width;
  final double depth;
  final double height;
  final Color color;
  final double radius;

  /// Garis tipis di tepi atas; memisahkan balok terang dari latar terang.
  final Color? edge;

  double get top => z + height;

  /// Keliling alas (berlawanan jarum jam) beserta normal tiap ruasnya.
  List<_Rim> _rim() {
    final hw = width / 2;
    final hd = depth / 2;
    final r = math.min(radius, math.min(hw, hd));
    final steps = r > 0.25 ? 8 : 3;
    final centers = [
      (x + hw - r, y + hd - r, 0.0),
      (x - hw + r, y + hd - r, math.pi / 2),
      (x - hw + r, y - hd + r, math.pi),
      (x + hw - r, y - hd + r, math.pi * 1.5),
    ];
    final points = <Offset>[];
    for (final (cx, cy, start) in centers) {
      for (var i = 0; i <= steps; i++) {
        final a = start + math.pi / 2 * i / steps;
        points.add(Offset(cx + r * math.cos(a), cy + r * math.sin(a)));
      }
    }
    return [
      for (var i = 0; i < points.length; i++)
        _Rim(points[i], points[(i + 1) % points.length]),
    ];
  }
}

class _Rim {
  const _Rim(this.a, this.b);

  final Offset a;
  final Offset b;

  Offset get middle => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);

  /// Normal keluar untuk keliling berlawanan jarum jam.
  Offset get normal {
    final d = b - a;
    final length = d.distance;
    return length == 0 ? Offset.zero : Offset(d.dy / length, -d.dx / length);
  }
}

/// Menggelapkan [color] sebanyak [amount] (0..1) dengan tetap menjaga ronanya.
Color shadeColor(Color color, double amount) {
  final k = 1 - amount.clamp(0.0, 1.0);
  return color.withValues(
    red: color.r * k,
    green: color.g * k,
    blue: color.b * k,
  );
}

/// Siluet sisi atas [box] di kanvas.
Path blockTopPath(BlockCamera camera, BlockBox box) => Path()
  ..addPolygon(
    [
      for (final rim in box._rim()) camera.project(rim.a.dx, rim.a.dy, box.top),
    ],
    true,
  );

/// Seluruh bidang [box] yang terlihat; dipakai untuk mengenali ketukan.
Path blockHitPath(BlockCamera camera, BlockBox box) {
  final path = blockTopPath(camera, box)..fillType = PathFillType.nonZero;
  for (final rim in box._rim()) {
    path.addPath(_sidePath(camera, box, rim), Offset.zero);
  }
  return path;
}

Path _sidePath(BlockCamera camera, BlockBox box, _Rim rim) => Path()
  ..addPolygon(
    [
      camera.project(rim.a.dx, rim.a.dy, box.z),
      camera.project(rim.b.dx, rim.b.dy, box.z),
      camera.project(rim.b.dx, rim.b.dy, box.top),
      camera.project(rim.a.dx, rim.a.dy, box.top),
    ],
    true,
  );

/// Menggambar [box]: sisi yang menghadap kamera, lalu bidang atasnya.
void paintBlock(Canvas canvas, BlockCamera camera, BlockBox box) {
  final fill = Paint()..isAntiAlias = true;
  // Garis setipis rambut sewarna isi menutup celah antarbidang.
  final seam = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7
    ..strokeJoin = StrokeJoin.round;

  for (final rim in box._rim()) {
    final n = rim.normal;
    final m = rim.middle;
    if (n == Offset.zero || !camera.facesCamera(n.dx, n.dy, m.dx, m.dy)) {
      continue;
    }
    final color = shadeColor(
      box.color,
      0.14 + 0.36 * camera.shadeOf(n.dx, n.dy),
    );
    final path = _sidePath(camera, box, rim);
    canvas
      ..drawPath(path, fill..color = color)
      ..drawPath(path, seam..color = color);
  }

  final top = blockTopPath(camera, box);
  canvas.drawPath(top, fill..color = box.color);
  final edge = box.edge;
  if (edge != null) {
    canvas.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round
        ..color = edge,
    );
  }
}

/// Bayangan [boxes] di lantai setinggi [z], sebagai satu bentuk supaya bagian
/// yang bertumpuk tidak menggelap dua kali.
Path blockShadowPath(
  BlockCamera camera,
  Iterable<BlockBox> boxes, {
  double z = 0,
}) {
  final shift = camera.shadowPerUnit;
  final path = Path()..fillType = PathFillType.nonZero;
  for (final box in boxes) {
    final dx = shift.dx * box.height;
    final dy = shift.dy * box.height;
    final hw = box.width / 2;
    final hd = box.depth / 2;
    final corners = [
      Offset(box.x - hw, box.y - hd),
      Offset(box.x + hw, box.y - hd),
      Offset(box.x + hw, box.y + hd),
      Offset(box.x - hw, box.y + hd),
    ];
    final hull = _convexHull([
      ...corners,
      for (final c in corners) c.translate(dx, dy),
    ]);
    path.addPolygon(
      [for (final p in hull) camera.project(p.dx, p.dy, z)],
      true,
    );
  }
  return path;
}

/// Andrew monotone chain; hasil berlawanan jarum jam.
List<Offset> _convexHull(List<Offset> points) {
  final sorted = [...points]..sort(
      (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy),
    );
  double cross(Offset o, Offset a, Offset b) =>
      (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);

  List<Offset> half(Iterable<Offset> source) {
    final out = <Offset>[];
    for (final p in source) {
      while (out.length >= 2 &&
          cross(out[out.length - 2], out.last, p) <= 0) {
        out.removeLast();
      }
      out.add(p);
    }
    return out..removeLast();
  }

  return [...half(sorted), ...half(sorted.reversed)];
}

/// `true` jika pengguna meminta gerakan dikurangi di pengaturan sistem.
/// Semua animasi balok memeriksanya sebelum berjalan.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;
