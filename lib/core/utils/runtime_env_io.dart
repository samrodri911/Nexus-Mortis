import 'dart:io' show Platform;
import 'dart:isolate';

/// Indica si el código se ejecuta dentro del entorno de pruebas unitarias `flutter test`.
bool get isFlutterTestEnv => Platform.environment.containsKey('FLUTTER_TEST');

/// Ejecuta una tarea de cómputo intensivo en un [Isolate] en plataformas nativas
/// (o en línea durante `flutter test`).
Future<T> runCpuTask<T>(T Function() computation) async {
  if (isFlutterTestEnv) {
    return computation();
  }
  return Isolate.run(computation);
}
