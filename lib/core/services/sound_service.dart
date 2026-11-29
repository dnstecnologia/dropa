import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Serviço centralizado para áudio da aplicação.
/// Todos os efeitos sonoros gerais e trilha ambiente foram removidos,
/// mantendo apenas o efeito sonoro de quando o jogador encontra uma relíquia.
class SoundService {
  SoundService._();

  static final AudioPlayer _relicPlayer = AudioPlayer();
  static bool _relicInitialized = false;
  static bool isMuted = false;

  static Future<void> _initRelicPlayer() async {
    if (_relicInitialized) return;
    try {
      await _relicPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _relicPlayer.setReleaseMode(ReleaseMode.stop);
      await _relicPlayer.setVolume(0.85);
      _relicInitialized = true;
    } catch (e) {
      debugPrint('[SoundService] Erro ao inicializar player de relíquia: $e');
    }
  }

  /// Toca o único efeito sonoro do app: quando o jogador encontra/valida uma relíquia.
  static Future<void> playRelicFound() async {
    if (isMuted) return;
    try {
      await _initRelicPlayer();
      await _relicPlayer.stop();
      await _relicPlayer.play(AssetSource('sounds/reward.mp3'));
    } catch (e) {
      debugPrint('[SoundService] Falha ao tocar som de relíquia encontrada: $e');
    }
  }

  /// Alterna o estado de mudo do efeito sonoro ao encontrar relíquia.
  static void toggleMute() {
    isMuted = !isMuted;
    if (isMuted) {
      stop();
    }
  }

  /// Interrompe a reprodução do efeito sonoro atual.
  static Future<void> stop() async {
    try {
      await _relicPlayer.stop();
    } catch (_) {}
  }

  /// Libera recursos do player de áudio.
  static Future<void> dispose() async {
    try {
      await _relicPlayer.dispose();
      _relicInitialized = false;
    } catch (_) {}
  }
}
