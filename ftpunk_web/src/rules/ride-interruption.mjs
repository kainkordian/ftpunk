// Ported from FTPunkDomain/RideInterruption.swift and FTPunkDevices/DeviceLinks.swift (plan 14). No browser APIs.

/** Why a workout or free ride is paused. The rider's own pause and the automatic stop-pedalling pause are the old ones; the other four are
 *  interruptions that used to end the ride and now wait for the rider instead. */
export const PAUSE_REASONS = Object.freeze(['manual', 'automatic', 'deviceLost', 'staleData', 'schedulingGap', 'trainerError']);
/** Everything except the rider's own pause resumes by itself once fresh pedalling arrives (when auto-pause is on). */
export const resumesAutomatically = reason => reason != null && reason !== 'manual';
/** The rider has to look at this pause: something other than they or the auto-pause caused it. */
export const isInterruption = reason => reason != null && reason !== 'manual' && reason !== 'automatic';

const TITLES = {
  manual: 'Paused', automatic: 'Paused, no pedalling', deviceLost: 'A device was lost', staleData: 'No power from the selected source',
  schedulingGap: 'The app was suspended, for example while the computer slept', trainerError: 'The trainer reported a problem',
};
/** A short phrase for the log line and the paused panel when no device name or detail is known. */
export const pauseTitle = reason => TITLES[reason] ?? 'Paused';
/** The second event line written with the standard pause event; null for the two plain pauses. */
export function pauseEventText(reason, detail = null) {
  if (!isInterruption(reason)) return null;
  const text = typeof detail === 'string' ? detail.trim() : '';
  return `Paused: ${text || pauseTitle(reason)}`;
}

/** What a device that dropped (or a trainer that failed) does to the ride that is running:
 *  'interrupt' (end it: the FTP test, which must stay valid or stop), 'pause' (wait for the rider), 'logOnly' (already paused: only note it)
 *  or 'ignore' (not running). Workouts and free rides (a training plan) pause; the FTP test ends exactly as before. */
export function interruptionAction(hasTrainingPlan, phase) {
  if (['completed', 'interrupted'].includes(phase)) return 'ignore';
  if (!hasTrainingPlan) return 'interrupt';
  if (phase === 'waiting' || phase === 'riding') return 'pause';
  if (phase === 'paused') return 'logOnly';
  return 'interrupt';
}

/** The paused panel's headline. `deviceName` is the device that dropped, `reconnecting` says it is being retried. */
export function pausePanelText(reason, deviceName = null, reconnecting = false) {
  switch (reason) {
    case 'automatic': return 'Paused · pedal to resume';
    case 'deviceLost': return deviceName ? (reconnecting ? `${deviceName} lost, reconnecting…` : `${deviceName} lost`) : 'A device was lost';
    case 'staleData': return deviceName ? `No power from ${deviceName}` : 'No power from the selected source';
    case 'schedulingGap': return 'The tab was suspended or the computer slept';
    case 'trainerError': return deviceName ? `${deviceName} reported a problem` : 'The trainer reported a problem';
    default: return 'Paused';
  }
}

/** The words a recording uses for a device that dropped and came back, so it always says which device it was. */
export const deviceLostText = (name, reason) => `${name} lost: ${reason}`;
export const deviceReconnectedText = (name, seconds) => `${name} reconnected after ${Math.max(0, Math.round(seconds))} s`;

const ROLES = ['trainer', 'externalPowerMeter', 'heartRate'];
/** The state rules for the devices a ride depends on, with no Bluetooth in them: which drops are retried, what the rider sees while a
 *  device is away, and how long it was gone. Every role ('connected' | 'reconnecting' | 'disconnected') is retried after a drop of its own. */
export class DeviceLinks {
  constructor() { this.states = {}; this.lostAt = {}; this.names = {}; }
  state(role) { return this.states[role] ?? 'disconnected'; }
  /** The device that is away, for "Reconnecting Assioma…". */
  reconnectingName(role) { return this.state(role) === 'reconnecting' ? this.names[role] ?? null : null; }
  get reconnectingRoles() { return ROLES.filter(role => this.state(role) === 'reconnecting'); }
  /** The device answered. Returns how many seconds it was away when this ends a reconnect, otherwise null. */
  connected(role, name, time) {
    const away = this.state(role) === 'reconnecting' && this.lostAt[role] != null ? Math.max(0, time - this.lostAt[role]) : null;
    this.states[role] = 'connected'; this.names[role] = name; delete this.lostAt[role];
    return away;
  }
  /** A device dropped without the rider asking: 'reconnect' when it was connected (or is already being retried), otherwise 'failure'. */
  dropped(role, name, time) {
    const state = this.state(role);
    if (state === 'connected') { this.states[role] = 'reconnecting'; this.lostAt[role] = time; this.names[role] = name ?? this.names[role] ?? role; return 'reconnect'; }
    if (state === 'reconnecting') return 'reconnect';
    this.states[role] = 'disconnected'; delete this.lostAt[role]; return 'failure';
  }
  /** A connection attempt ended without a connection. While reconnecting that only means "try again". */
  attemptFailed(role) {
    if (this.state(role) === 'reconnecting') return 'reconnect';
    this.states[role] = 'disconnected'; delete this.lostAt[role]; return 'failure';
  }
  /** The rider disconnected the device (or picked another one): no retry, nothing to wait for. */
  riderDisconnected(role) { this.states[role] = 'disconnected'; delete this.lostAt[role]; delete this.names[role]; }
}
