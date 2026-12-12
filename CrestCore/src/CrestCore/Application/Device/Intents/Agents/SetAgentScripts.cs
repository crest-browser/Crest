using CrestCore.Application;

namespace CrestCore.Contracts;

/// Lets agents run scripts in a page's own world in `SpaceId` and every Space
/// of its group, which browse with one session, or stops them. Agents always
/// read and act on pages from a world of their own. Refused with
/// `AgentSpaceUnavailable` for a Space agents don't reach, and with
/// `AgentScriptsOrSignIn` while agents may sign in with saved passwords in
/// the group.
public sealed record SetAgentScripts(Guid SpaceId, bool RunsScripts) : AgentIntent {
    #region Actions - Device

    internal override void Apply(Device device, DeviceTurn turn) {
        var group = device.AgentGroup(SpaceId);
        device.ReviseAgents(turn.Changes, preferences => preferences.RunningScripts(SpaceId, group, RunsScripts));
    }

    #endregion
}
