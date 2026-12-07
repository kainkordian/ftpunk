import { test, assert, equal } from './harness.mjs';
import { PAUSE_REASONS, resumesAutomatically, isInterruption, pauseEventText, interruptionAction, pausePanelText, deviceLostText, deviceReconnectedText, DeviceLinks } from '../src/rules/ride-interruption.mjs';
import { AutoPause } from '../src/rules/ride-summary.mjs';
import { pausedNotice } from '../src/rules/dashboard.mjs';

// Mirrors Tests/FTPunkTests RideInterruption and DeviceLinks tests (plan 14).
test('Pause reasons: only the rider\'s own pause waits for them, plain pauses are no interruption', () => {
  equal(PAUSE_REASONS.length, 6);
  equal(PAUSE_REASONS.filter(resumesAutomatically), ['automatic', 'deviceLost', 'staleData', 'schedulingGap', 'trainerError']);
  equal(PAUSE_REASONS.filter(isInterruption), ['deviceLost', 'staleData', 'schedulingGap', 'trainerError']);
  assert(!resumesAutomatically(null)); assert(!isInterruption(null));
});
test('A lost device ends the FTP test but pauses a workout or free ride', () => {
  for (const phase of ['waiting', 'warmup', 'ramp', 'cooldown']) equal(interruptionAction(false, phase), 'interrupt');
  equal(interruptionAction(true, 'waiting'), 'pause'); equal(interruptionAction(true, 'riding'), 'pause'); equal(interruptionAction(true, 'paused'), 'logOnly');
  for (const plan of [true, false]) { equal(interruptionAction(plan, 'completed'), 'ignore'); equal(interruptionAction(plan, 'interrupted'), 'ignore'); }
});
test('Pause event and panel texts name the device and the reason', () => {
  equal(pauseEventText('manual'), null); equal(pauseEventText('automatic', 'x'), null);
  equal(pauseEventText('deviceLost', ' Power meter disconnected. '), 'Paused: Power meter disconnected.');
  equal(pauseEventText('staleData'), 'Paused: No power from the selected source');
  equal(pausePanelText('automatic'), 'Paused · pedal to resume');
  equal(pausePanelText('deviceLost', 'Assioma', true), 'Assioma lost, reconnecting…'); equal(pausePanelText('deviceLost', 'Assioma'), 'Assioma lost'); equal(pausePanelText('deviceLost'), 'A device was lost');
  equal(pausePanelText('staleData', 'KICKR'), 'No power from KICKR'); equal(pausePanelText('trainerError'), 'The trainer reported a problem');
  equal(pausePanelText('schedulingGap'), 'The tab was suspended or the computer slept'); equal(pausePanelText('manual'), 'Paused');
  equal(deviceLostText('Assioma', 'Power meter disconnected.'), 'Assioma lost: Power meter disconnected.');
  equal(deviceReconnectedText('Assioma', 12.4), 'Assioma reconnected after 12 s'); equal(deviceReconnectedText('Assioma', -1), 'Assioma reconnected after 0 s');
});
test('Device links retry every role after a drop and report how long it was away', () => {
  const links = new DeviceLinks();
  for (const role of ['trainer', 'externalPowerMeter', 'heartRate']) {
    equal(links.state(role), 'disconnected'); equal(links.connected(role, 'D', 0), null); equal(links.state(role), 'connected');
    equal(links.dropped(role, 'D', 10), 'reconnect'); equal(links.state(role), 'reconnecting'); equal(links.reconnectingName(role), 'D');
    equal(links.attemptFailed(role), 'reconnect'); equal(links.dropped(role, 'D', 12), 'reconnect');
  }
  equal(links.reconnectingRoles, ['trainer', 'externalPowerMeter', 'heartRate']);
  equal(links.connected('trainer', 'D', 17.5), 7.5); equal(links.reconnectingName('trainer'), null); equal(links.reconnectingRoles, ['externalPowerMeter', 'heartRate']);
  links.riderDisconnected('heartRate'); equal(links.state('heartRate'), 'disconnected'); equal(links.connected('heartRate', 'D', 30), null);
  const fresh = new DeviceLinks(); equal(fresh.dropped('trainer', 'D', 0), 'failure'); equal(fresh.attemptFailed('trainer'), 'failure'); equal(fresh.state('trainer'), 'disconnected');
});
test('Auto-pause resumes an interruption pause after 2 pedalled seconds, only once the devices are back', () => {
  const a = new AutoPause(), u = (time, canResume) => a.update({ time, phase: 'paused', power: 150, cadence: 90, canResume, pausedByInterruption: true });
  equal(u(0, false), null); equal(u(5, false), null); equal(u(6, true), null); equal(u(7.9, true), null); equal(u(8, true), 'resume');
  const manual = new AutoPause(); equal(manual.update({ time: 0, phase: 'paused', power: 150, canResume: true, pausedByInterruption: false }), null);
  equal(manual.update({ time: 10, phase: 'paused', power: 150, canResume: true, pausedByInterruption: false }), null);
});
test('The paused banner explains an interruption and keeps the plain pause text', () => {
  equal(pausedNotice({ reason: 'manual', reasonText: 'Paused' }), 'Trainer released. Progress is paused. Pedal before resuming.');
  equal(pausedNotice({ reason: 'automatic', reasonText: 'Paused · pedal to resume' }), 'Trainer released. Progress is paused. Pedal before resuming.');
  equal(pausedNotice({ reason: 'staleData', reasonText: 'No power from KICKR' }), 'No power from KICKR. Progress is paused: resume when it is back, or save and end.');
  equal(pausedNotice({ reason: 'deviceLost', reasonText: 'Assioma lost, reconnecting…' }), 'Assioma lost, reconnecting… Progress is paused: resume when it is back, or save and end.');
});
