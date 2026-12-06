/// Indica si el código se ejecuta dentro del entorno de pruebas unitarias `flutter test`.
bool get isFlutterTestEnv => false;

/// En Flutter Web no existe `Isolate.run`; cede un turno al event loop antes
/// de ejecutar el cómputo de manera cooperativa y determinista.
Future<T> runCpuTask<T>(T Function() computation) {
  return Future<T>.delayed(Duration.zero, computation);
}
