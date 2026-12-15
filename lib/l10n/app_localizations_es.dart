// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Hexa Suite';

  @override
  String get playerRoleLabel => 'JUGADOR';

  @override
  String get guestNameLabel => 'Invitado';

  @override
  String get statusOffline => 'Sin conexión';

  @override
  String get statusOnline => 'Sincronizado';

  @override
  String get homeFooterTagline => 'Tres formas de jugar.';

  @override
  String get progressLoadWarning =>
      'No se pudo cargar el progreso guardado. Puedes seguir jugando con normalidad.';

  @override
  String get noRecord => 'Sin récord';

  @override
  String bestScoreLabel(int score) {
    return 'Récord: $score';
  }

  @override
  String get modeEndless => 'Infinito';

  @override
  String get modeLevels => 'Niveles';

  @override
  String get playAction => 'Jugar';

  @override
  String get variantHexaLinesTitle => 'Hexa Lines';

  @override
  String get variantHexaLinesDescription =>
      'Completa líneas hexagonales en tres ejes.';

  @override
  String get variantHexaMergeTitle => 'Hexa Merge';

  @override
  String get variantHexaMergeDescription =>
      'Desliza y fusiona fichas hasta 2048.';

  @override
  String get emptyVariantsMessage =>
      'No hay variantes de juego disponibles en este momento.';

  @override
  String get scoreLabel => 'Puntuación';

  @override
  String get bestLabel => 'Mejor';

  @override
  String get trayLabel => 'Piezas';

  @override
  String get backToHomeTooltip => 'Volver al inicio';

  @override
  String get undoTooltip => 'Deshacer';

  @override
  String get redoTooltip => 'Rehacer';

  @override
  String get pauseTooltip => 'Pausar';

  @override
  String get pauseAction => 'Pausar';

  @override
  String get pausedTitle => 'Pausa';

  @override
  String get resumeAction => 'Reanudar';

  @override
  String get exitAction => 'Salir';

  @override
  String get variantUnavailableMessage =>
      'Esta variante de juego aún no está disponible.';

  @override
  String streakLabel(int count) {
    return 'Racha x$count';
  }

  @override
  String get hudStreakLabel => 'Racha';

  @override
  String hudStreakMultiplier(int count) {
    return '×$count';
  }

  @override
  String targetTileLabel(int value) {
    return 'Objetivo: $value';
  }

  @override
  String get hudTargetLabel => 'Objetivo';

  @override
  String highestTileLabel(int value) {
    return 'Ficha máxima: $value';
  }

  @override
  String get hudHighestTileLabel => 'Máxima';

  @override
  String get rejectionInvalidMove => 'Ese movimiento no es válido.';

  @override
  String get rejectionHexaLinesInvalidMove =>
      'Esa pieza no se puede colocar ahí.';

  @override
  String get rejectionHexaMergeBlockedSlide =>
      'Ninguna ficha puede deslizarse en esa dirección.';

  @override
  String get rejectionGameOver =>
      'La partida ha terminado. No se pueden hacer más movimientos.';

  @override
  String get rejectionResolving => 'Espera a que termine el movimiento actual.';

  @override
  String get unexpectedTurnError =>
      'Ocurrió un error al aplicar tu movimiento. Inténtalo de nuevo.';

  @override
  String get progressSaveWarning =>
      'No se pudo guardar tu progreso. Tu puntuación final se muestra abajo.';

  @override
  String get gameOverTitle => 'Fin de la partida';

  @override
  String get victoryTitle => '¡Victoria!';

  @override
  String get newRecordBadge => '¡Nuevo récord!';

  @override
  String get finalScoreLabel => 'Puntuación final';

  @override
  String get bestScoreTitle => 'Mejor puntuación';

  @override
  String get playAgainAction => 'Jugar de nuevo';

  @override
  String get keepGoingAction => 'Seguir jugando';

  @override
  String get homeAction => 'Inicio';

  @override
  String get resumeSessionTitle => '¿Continuar partida?';

  @override
  String get resumeSessionMessage =>
      'Tienes una partida sin terminar. ¿Quieres continuar donde lo dejaste o empezar una nueva partida?';

  @override
  String get continueAction => 'Continuar';

  @override
  String get newGameAction => 'Nueva partida';

  @override
  String get sessionSaveWarning =>
      'No se pudo guardar la partida en curso. Puedes seguir jugando con normalidad.';

  @override
  String get slidePadLabel => 'Deslizar';

  @override
  String get slideDirectionEast => 'Deslizar al este';

  @override
  String get slideDirectionSouthEast => 'Deslizar al sureste';

  @override
  String get slideDirectionSouthWest => 'Deslizar al suroeste';

  @override
  String get slideDirectionWest => 'Deslizar al oeste';

  @override
  String get slideDirectionNorthWest => 'Deslizar al noroeste';

  @override
  String get slideDirectionNorthEast => 'Deslizar al noreste';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsBackTooltip => 'Volver';

  @override
  String get settingsAppearanceTitle => 'Apariencia';

  @override
  String get settingsThemeLabel => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get settingsLanguageTitle => 'Idioma';

  @override
  String get settingsLanguageLabel => 'Idioma de la aplicación';

  @override
  String get languageSystem => 'Sistema';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get settingsSaveWarning =>
      'No se pudieron guardar tus preferencias. Los cambios seguirán aplicándose en esta sesión.';

  @override
  String get settingsAudioTitle => 'Audio';

  @override
  String get settingsSfxLabel => 'Efectos de sonido';

  @override
  String get settingsSfxVolumeLabel => 'Volumen';

  @override
  String levelProgressLabel(int completed, int total, int stars, int maxStars) {
    return 'Niveles $completed/$total · ★ $stars/$maxStars';
  }

  @override
  String levelNumberLabel(int number) {
    return 'Nivel $number';
  }

  @override
  String levelLockedMessage(int number) {
    return 'Completa primero el nivel $number';
  }

  @override
  String get levelUnavailableMessage => 'No se pudo cargar este nivel.';

  @override
  String get levelStatusLocked => 'Bloqueado';

  @override
  String get levelStatusAvailable => 'Disponible';

  @override
  String get levelStatusCompleted => 'Completado';

  @override
  String get emptyLevelsMessage => 'Todavía no hay niveles disponibles.';

  @override
  String get levelsLoadWarning =>
      'No se pudieron cargar los niveles. Inténtalo más tarde.';

  @override
  String get variantHexaFitTitle => 'Hexa Fit';

  @override
  String get variantHexaFitDescription => 'Gira y encaja piezas en la figura.';

  @override
  String get rotateLeftAction => 'Girar izquierda';

  @override
  String get rotateRightAction => 'Girar derecha';

  @override
  String get rotateClockwiseTooltip => 'Girar en sentido horario';

  @override
  String get rotateCounterClockwiseTooltip => 'Girar en sentido antihorario';

  @override
  String get rejectionHexaFitOutOfShape =>
      'Esa pieza no cabe dentro de la figura.';

  @override
  String get rejectionHexaFitOverlap =>
      'Esa pieza se superpone con otra pieza.';

  @override
  String get hudTimeLabel => 'Tiempo';

  @override
  String get hudMovesLabel => 'Movimientos';

  @override
  String get resultTimeTakenLabel => 'Tiempo';

  @override
  String get resultMovesMadeLabel => 'Movimientos';

  @override
  String get nextLevelAction => 'Siguiente nivel';

  @override
  String get retryAction => 'Reintentar';

  @override
  String get levelsAction => 'Niveles';

  @override
  String get allLevelsCompletedMessage => '¡Completaste todos los niveles!';

  @override
  String get nextLevelUnavailableMessage =>
      'No se pudo cargar el siguiente nivel.';

  @override
  String levelStarsLabel(int stars, int maxStars) {
    return '$stars de $maxStars estrellas';
  }

  @override
  String hudRemainingStarsLabel(int stars, int maxStars) {
    return '$stars de $maxStars estrellas restantes';
  }

  @override
  String get titleEyebrow => 'La colección de puzles hexagonales';

  @override
  String get titleHeadline => 'HEXA';

  @override
  String get titleSubheadline => 'SUITE';

  @override
  String get titlePlayAction => 'Jugar';

  @override
  String get titleFooterTagline => 'Tu próximo puzle empieza aquí';

  @override
  String get signInTitle => 'Iniciar sesión';

  @override
  String get signInSubtitle =>
      'Inicia sesión para respaldar y unificar tu progreso entre dispositivos.';

  @override
  String get identifierLabel => 'Correo o usuario';

  @override
  String get identifierHint => 'tu@correo.com o JugadorUno';

  @override
  String get passwordLabel => 'Contraseña';

  @override
  String get showPasswordTooltip => 'Mostrar contraseña';

  @override
  String get hidePasswordTooltip => 'Ocultar contraseña';

  @override
  String get signInAction => 'Iniciar sesión';

  @override
  String get continueAsGuestAction => 'Continuar como invitado';

  @override
  String get noAccountPrompt => '¿No tienes una cuenta?';

  @override
  String get createAccountAction => 'Crear cuenta';

  @override
  String get validationIdentifierRequired => 'Ingresa tu correo o usuario.';

  @override
  String get validationPasswordRequired => 'Ingresa tu contraseña.';

  @override
  String get authLoginValidationError =>
      'Revisa tu correo, usuario y contraseña e inténtalo de nuevo.';

  @override
  String get authInvalidCredentialsError =>
      'Credenciales inválidas. Verifica tu correo, usuario o contraseña e inténtalo de nuevo.';

  @override
  String get authNetworkUnavailableMessage =>
      'No se pudo conectar con el servidor. Puedes continuar como invitado sin perder tu progreso local.';

  @override
  String get authUnexpectedError =>
      'No se pudo iniciar sesión en este momento. Inténtalo de nuevo.';

  @override
  String get authBackTooltip => 'Volver';

  @override
  String get settingsAccountTitle => 'Cuenta';

  @override
  String get settingsAccountGuestTitle => 'Jugando como invitado';

  @override
  String get settingsAccountGuestDescription =>
      'Inicia sesión para vincular tu progreso a tu cuenta.';

  @override
  String get homeIdentitySignInTooltip => 'Iniciar sesión';

  @override
  String get homeIdentityAccountTooltip => 'Ajustes de cuenta';

  @override
  String get createAccountTitle => 'Crear cuenta';

  @override
  String get createAccountSubtitle =>
      'Crea una cuenta para respaldar tu progreso y jugar entre dispositivos.';

  @override
  String get usernameLabel => 'Usuario';

  @override
  String get usernameHint => 'JugadorUno';

  @override
  String get emailLabel => 'Correo electrónico';

  @override
  String get emailHint => 'tu@correo.com';

  @override
  String get passwordRegisterHelper => 'Mínimo 8 caracteres';

  @override
  String get alreadyHaveAccountPrompt => '¿Ya tienes una cuenta?';

  @override
  String get validationUsernameRequired => 'Ingresa un nombre de usuario.';

  @override
  String get validationEmailRequired => 'Ingresa tu correo electrónico.';

  @override
  String get validationEmailInvalid => 'Ingresa un correo electrónico válido.';

  @override
  String get validationPasswordTooShort =>
      'La contraseña debe tener al menos 8 caracteres.';

  @override
  String get authDuplicateEmailError =>
      'Ese correo electrónico ya está registrado. Prueba con otro correo o inicia sesión.';

  @override
  String get authDuplicateUsernameError =>
      'Ese nombre de usuario ya está en uso. Elige otro nombre de usuario.';

  @override
  String get authDuplicateAccountError =>
      'Ya existe una cuenta con ese correo o nombre de usuario.';

  @override
  String get authRegisterValidationError =>
      'Revisa tu usuario, correo y contraseña e inténtalo de nuevo.';

  @override
  String get authRegisterUnexpectedError =>
      'No se pudo crear tu cuenta en este momento. Inténtalo de nuevo.';

  @override
  String registerSuccessMessage(String username) {
    return '¡Cuenta creada! Bienvenido, $username.';
  }

  @override
  String get sessionExpiredTitle => 'Sesión expirada';

  @override
  String get sessionExpiredMessage =>
      'Tu sesión expiró. Tu progreso local está a salvo: inicia sesión de nuevo para seguir sincronizando.';

  @override
  String get dismissAction => 'Descartar';

  @override
  String get syncNowAction => 'Sincronizar';

  @override
  String get syncStatusSynced => 'Progreso sincronizado';

  @override
  String get syncStatusSyncing => 'Sincronizando progreso...';

  @override
  String get syncStatusPending => 'Progreso pendiente de sincronizar';

  @override
  String get syncStatusOfflinePending =>
      'Sin conexión — progreso pendiente de sincronizar';

  @override
  String get syncStatusOffline =>
      'Sin conexión — no se pudo conectar con el servidor';

  @override
  String get syncStatusNotSynced => 'Listo para sincronizar';

  @override
  String get signOutAction => 'Cerrar sesión';

  @override
  String get signOutUnsyncedTitle => 'Progreso sin sincronizar';

  @override
  String get signOutUnsyncedMessage =>
      'Tienes progreso sin sincronizar que no se pudo subir sin conexión. ¿Cerrar sesión de todas formas? El progreso local de tu cuenta permanecerá en este dispositivo hasta que vuelvas a iniciar sesión.';

  @override
  String get cancelAction => 'Cancelar';

  @override
  String get signOutAnywayAction => 'Cerrar sesión igualmente';

  @override
  String get leaderboardTitle => 'Clasificación';

  @override
  String get leaderboardEmptyMessage =>
      'Aún no hay nadie en la clasificación. ¡Sé el primero!';

  @override
  String get leaderboardErrorMessage =>
      'No se pudo cargar la clasificación. Revisa tu conexión.';

  @override
  String leaderboardRank(int rank) {
    return '#$rank';
  }

  @override
  String get leaderboardYouBadge => 'Tú';

  @override
  String get leaderboardGuestCallToAction =>
      'Inicia sesión para aparecer en la clasificación';

  @override
  String get leaderboardStaleNotice => 'Datos sin actualizar';

  @override
  String get leaderboardHeading => 'La clasificación.';

  @override
  String get leaderboardSubtitle => 'Mira cómo te comparas en cada juego.';

  @override
  String get leaderboardGameVariantLabel => 'Variante de juego';

  @override
  String get leaderboardRankingsHeading => 'Posiciones';

  @override
  String get leaderboardScoreColumn => 'Puntos';

  @override
  String get leaderboardLeaderTag => 'Líder';

  @override
  String get leaderboardYourPositionTag => 'Tu posición';

  @override
  String get leaderboardYourStandingTitle => 'Tu posición';

  @override
  String leaderboardPointsBehindLeader(int points) {
    String _temp0 = intl.Intl.pluralLogic(
      points,
      locale: localeName,
      other: 'A $points puntos del líder',
      one: 'A 1 punto del líder',
    );
    return '$_temp0';
  }

  @override
  String get leaderboardTiedWithLeader => 'Empatado con el líder';

  @override
  String get leaderboardLeadingStandings => '¡Lideras la clasificación!';
}
