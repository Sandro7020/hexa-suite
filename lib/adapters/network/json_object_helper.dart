/// Coerces a decoded JSON value into a `Map<String, Object?>`, throwing
/// [FormatException] when [value] is not a JSON object.
Map<String, Object?> coerceJsonObject(Object? value, {String? label}) {
  if (value is! Map<Object?, Object?>) {
    throw FormatException(
      label == null ? 'Expected JSON object' : 'Expected JSON object for $label',
    );
  }
  return <String, Object?>{
    for (final entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
}
