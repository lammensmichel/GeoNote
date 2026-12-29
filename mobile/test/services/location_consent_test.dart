import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geonote/services/location_consent.dart';
import 'package:geonote/services/location_service.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Consentement avant la premiere demande de position (#4).
void main() {
  late List<String> calls;
  late LocationPermission permission;
  late LocationPermission afterRequest;
  late int prompts;
  late bool? answer;

  const here = LatLng(50.85, 4.35);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocationConsent.resetForTest();
    calls = [];
    prompts = 0;
    answer = true;
    permission = LocationPermission.denied;
    afterRequest = LocationPermission.whileInUse;
    LocationConsent.prompt = () async {
      prompts++;
      calls.add('volet');
      return answer;
    };
    LocationService.serviceEnabled = () async => true;
    LocationService.checkPermission = () async => permission;
    LocationService.requestPermission = () async {
      calls.add('systeme');
      return afterRequest;
    };
    LocationService.readPosition = () async => here;
  });

  test('le volet passe avant la question du systeme', () async {
    expect(await LocationService.getCurrentLocation(), here);
    expect(calls, ['volet', 'systeme']);
  });

  test('« Autoriser » est retenu : plus de volet ensuite, meme apres un redemarrage', () async {
    await LocationService.getCurrentLocation();
    expect(await LocationService.getCurrentLocation(), here);
    expect(prompts, 1);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocationConsent.prefsKey), 'accepted');
    LocationConsent.resetForTest();
    LocationConsent.prompt = () async {
      prompts++;
      return false;
    };
    await LocationService.getCurrentLocation();
    expect(prompts, 1);
  });

  test('« Pas maintenant » : rien n\'est demande au systeme, ni au chargement suivant', () async {
    answer = false;
    expect(await LocationService.getCurrentLocation(), isNull);
    expect(await LocationService.getCurrentLocation(), isNull);
    expect(calls, ['volet']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocationConsent.prefsKey), 'declined');
  });

  test('apres « Pas maintenant », un bouton qui demande la position remontre le volet', () async {
    answer = false;
    await LocationService.getCurrentLocation();
    answer = true;
    expect(await LocationService.getCurrentLocation(userAction: true), here);
    expect(calls, ['volet', 'volet', 'systeme']);
  });

  test('volet ferme sans choix : rien demande, rien enregistre', () async {
    answer = null;
    expect(await LocationService.getCurrentLocation(), isNull);
    expect(await LocationService.getCurrentLocation(), isNull);
    expect(calls, ['volet']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocationConsent.prefsKey), isNull);
  });

  test('sans volet installe, on ne demande jamais au systeme', () async {
    LocationConsent.prompt = null;
    expect(await LocationService.getCurrentLocation(), isNull);
    expect(calls, isEmpty);
  });

  test('position deja autorisee dans le telephone : pas de volet', () async {
    permission = LocationPermission.whileInUse;
    expect(await LocationService.getCurrentLocation(), here);
    expect(calls, isEmpty);
  });

  test('refus definitif du systeme : pas de volet, pas de question', () async {
    permission = LocationPermission.deniedForever;
    expect(await LocationService.getCurrentLocation(), isNull);
    expect(calls, isEmpty);
  });

  test('plusieurs ecrans en meme temps : un seul volet', () async {
    final pending = Completer<bool?>();
    LocationConsent.prompt = () {
      prompts++;
      return pending.future;
    };
    final a = LocationService.getCurrentLocation();
    final b = LocationService.currentOrDefault();
    await Future<void>.delayed(Duration.zero);
    pending.complete(true);
    expect(await a, here);
    expect(await b, here);
    expect(prompts, 1);
  });

  test('le temps de lecture du volet ne compte pas dans le delai', () async {
    final pending = Completer<bool?>();
    LocationConsent.prompt = () => pending.future;
    final result = LocationService.getCurrentLocation(timeout: const Duration(milliseconds: 20));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    pending.complete(true);
    expect(await result, here);
  });

  test('le systeme qui ne repond pas reste borne par le delai', () async {
    LocationService.requestPermission = () => Completer<LocationPermission>().future;
    expect(
      LocationService.getCurrentLocation(timeout: const Duration(milliseconds: 20)),
      throwsA(isA<TimeoutException>()),
    );
  });
}
