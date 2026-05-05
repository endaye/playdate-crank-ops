import "CoreLibs/object"
import "CoreLibs/graphics"
import "CoreLibs/timer"

local pd <const> = playdate
local gfx <const> = pd.graphics

local SCREEN_W <const> = 400
local SCREEN_H <const> = 240
local LIST_TOP <const> = 44
local LIST_BOTTOM <const> = 212
local ROW_H <const> = 22

local state = {
  screen = "list",
  selectedJob = 1,
  selectedPreset = 1,
  detailScroll = 1,
  frame = 0,
  notice = "A open  B back",
}

local presets = {
  {
    title = "Fix failing tests",
    prompt = "Inspect the repo, run tests, and repair failures.",
  },
  {
    title = "Summarize deploy logs",
    prompt = "Read the latest server logs and summarize the production issue.",
  },
  {
    title = "Continue coding task",
    prompt = "Resume the last interrupted implementation task on the server.",
  },
  {
    title = "Review latest patch",
    prompt = "Review the latest patch and report bugs, regressions, and risks.",
  },
}

local jobs = {
  {
    id = 1,
    title = "Fix login timeout",
    prompt = "Check the auth service and patch the timeout regression.",
    status = "running",
    requiresApproval = false,
    log = {
      "[agent] opened repo",
      "[agent] found regression in retry loop",
      "[agent] writing patch",
    },
    tick = 0,
  },
  {
    id = 2,
    title = "Investigate CI failure",
    prompt = "Read failing CI logs and identify the first broken step.",
    status = "waiting",
    requiresApproval = true,
    log = {
      "[agent] fetched workflow logs",
      "[agent] isolated failing test target",
      "[agent] waiting for approval before changing lockfile",
    },
    tick = 0,
  },
}

local nextJobID = 3

local function clamp(value, minValue, maxValue)
  if value < minValue then
    return minValue
  end
  if value > maxValue then
    return maxValue
  end
  return value
end

local function selectedJob()
  return jobs[state.selectedJob]
end

local function pushLog(job, message)
  table.insert(job.log, message)
  if #job.log > 24 then
    table.remove(job.log, 1)
  end
end

local function statusLabel(job)
  if job.requiresApproval and job.status == "waiting" then
    return "WAIT APPROVAL"
  end
  return string.upper(job.status)
end

local Transport = {}

function Transport.createJob(preset)
  local job = {
    id = nextJobID,
    title = preset.title,
    prompt = preset.prompt,
    status = "queued",
    requiresApproval = false,
    log = {
      "[client] queued from playdate",
      "[server] accepted job",
      "[agent] booting worker",
    },
    tick = 0,
  }

  nextJobID = nextJobID + 1
  table.insert(jobs, 1, job)
  state.selectedJob = 1
  state.notice = "Queued job #" .. tostring(job.id)
end

function Transport.approve(job)
  job.requiresApproval = false
  job.status = "running"
  pushLog(job, "[client] approval sent")
  pushLog(job, "[agent] continuing execution")
  state.notice = "Approved job #" .. tostring(job.id)
end

function Transport.retry(job)
  job.requiresApproval = false
  job.status = "running"
  job.tick = 0
  pushLog(job, "[client] retry requested")
  pushLog(job, "[agent] restarting task")
  state.notice = "Retried job #" .. tostring(job.id)
end

function Transport.cancel(job)
  job.requiresApproval = false
  job.status = "cancelled"
  pushLog(job, "[client] cancel requested")
  pushLog(job, "[server] job cancelled")
  state.notice = "Cancelled job #" .. tostring(job.id)
end

local function updateFakeJobs()
  for _, job in ipairs(jobs) do
    if job.status == "queued" or job.status == "running" then
      job.tick = job.tick + 1
    end

    if job.status == "queued" and job.tick == 45 then
      job.status = "running"
      pushLog(job, "[agent] started execution")
    elseif job.status == "running" and job.tick == 120 then
      if job.id % 2 == 0 then
        job.status = "waiting"
        job.requiresApproval = true
        pushLog(job, "[agent] wants approval before destructive step")
      else
        pushLog(job, "[agent] writing final summary")
      end
    elseif job.status == "running" and job.tick == 180 then
      job.status = "done"
      pushLog(job, "[agent] task finished")
    end
  end
end

local function drawChrome(title, subtitle)
  gfx.clear(gfx.kColorWhite)
  gfx.setColor(gfx.kColorBlack)
  gfx.fillRect(0, 0, SCREEN_W, 28)
  gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
  gfx.drawText(title, 12, 7)
  gfx.setImageDrawMode(gfx.kDrawModeCopy)
  gfx.drawText(subtitle, 12, 32)
  gfx.drawLine(0, 40, SCREEN_W, 40)
  gfx.drawLine(0, 216, SCREEN_W, 216)
  gfx.drawText(state.notice, 12, 221)
end

local function drawListScreen()
  drawChrome("AI Remote", "Jobs")

  for i, job in ipairs(jobs) do
    local y = LIST_TOP + (i - 1) * ROW_H
    if y + ROW_H > LIST_BOTTOM then
      break
    end

    if i == state.selectedJob then
      gfx.fillRoundRect(8, y - 2, SCREEN_W - 16, 20, 6)
      gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    else
      gfx.setImageDrawMode(gfx.kDrawModeCopy)
    end

    gfx.drawText(job.title, 16, y)
    gfx.drawTextAligned(statusLabel(job), SCREEN_W - 20, y, kTextAlignment.right)
  end

  gfx.setImageDrawMode(gfx.kDrawModeCopy)
  gfx.drawText("A details  Right compose", 12, 198)
end

local function drawComposeScreen()
  local preset = presets[state.selectedPreset]

  drawChrome("AI Remote", "New task")
  gfx.drawText("Preset command", 12, 54)
  gfx.drawRoundRect(12, 76, SCREEN_W - 24, 44, 6)
  gfx.drawText(preset.title, 20, 90)
  gfx.drawText("Prompt", 12, 132)
  gfx.drawRoundRect(12, 152, SCREEN_W - 24, 46, 6)
  gfx.drawTextInRect(preset.prompt, 20, 160, SCREEN_W - 40, 34)
  gfx.drawText("Left/Right change  A send", 12, 198)
end

local function drawDetailScreen()
  local job = selectedJob()
  if not job then
    return
  end

  drawChrome("AI Remote", "Job #" .. tostring(job.id))
  gfx.drawText(job.title, 12, 54)
  gfx.drawText("Status: " .. statusLabel(job), 12, 72)
  gfx.drawText("Prompt:", 12, 92)
  gfx.drawTextInRect(job.prompt, 12, 108, SCREEN_W - 24, 30)
  gfx.drawText("Log", 12, 142)
  gfx.drawRoundRect(12, 158, SCREEN_W - 24, 48, 6)

  local visibleLines = 3
  local maxStart = math.max(1, #job.log - visibleLines + 1)
  state.detailScroll = clamp(state.detailScroll, 1, maxStart)

  for i = 0, visibleLines - 1 do
    local line = job.log[state.detailScroll + i]
    if line then
      gfx.drawTextInRect(line, 20, 166 + i * 12, SCREEN_W - 40, 12)
    end
  end

  if job.requiresApproval then
    gfx.drawText("A approve  Left retry  Right cancel", 12, 198)
  else
    gfx.drawText("Up/Down scroll log", 12, 198)
  end
end

local function moveSelection(delta)
  if state.screen == "list" then
    state.selectedJob = clamp(state.selectedJob + delta, 1, #jobs)
  elseif state.screen == "compose" then
    state.selectedPreset = clamp(state.selectedPreset + delta, 1, #presets)
  elseif state.screen == "detail" then
    local job = selectedJob()
    if job then
      local maxStart = math.max(1, #job.log - 2)
      state.detailScroll = clamp(state.detailScroll + delta, 1, maxStart)
    end
  end
end

local function onAPressed()
  if state.screen == "list" then
    state.screen = "detail"
    state.detailScroll = 1
    state.notice = "B back"
  elseif state.screen == "compose" then
    Transport.createJob(presets[state.selectedPreset])
    state.screen = "list"
  elseif state.screen == "detail" then
    local job = selectedJob()
    if job and job.requiresApproval then
      Transport.approve(job)
    end
  end
end

local function onBPressed()
  if state.screen == "detail" or state.screen == "compose" then
    state.screen = "list"
    state.notice = "A open  Right compose"
  end
end

local function onLeftPressed()
  if state.screen == "compose" then
    moveSelection(-1)
  elseif state.screen == "detail" then
    local job = selectedJob()
    if job and job.requiresApproval then
      Transport.retry(job)
    end
  end
end

local function onRightPressed()
  if state.screen == "list" then
    state.screen = "compose"
    state.notice = "B back"
  elseif state.screen == "compose" then
    moveSelection(1)
  elseif state.screen == "detail" then
    local job = selectedJob()
    if job and job.requiresApproval then
      Transport.cancel(job)
    end
  end
end

function pd.update()
  state.frame = state.frame + 1

  if state.frame % 4 == 0 then
    updateFakeJobs()
  end

  if pd.buttonJustPressed(pd.kButtonUp) then
    moveSelection(-1)
  end
  if pd.buttonJustPressed(pd.kButtonDown) then
    moveSelection(1)
  end
  if pd.buttonJustPressed(pd.kButtonA) then
    onAPressed()
  end
  if pd.buttonJustPressed(pd.kButtonB) then
    onBPressed()
  end
  if pd.buttonJustPressed(pd.kButtonLeft) then
    onLeftPressed()
  end
  if pd.buttonJustPressed(pd.kButtonRight) then
    onRightPressed()
  end

  if state.screen == "list" then
    drawListScreen()
  elseif state.screen == "compose" then
    drawComposeScreen()
  elseif state.screen == "detail" then
    drawDetailScreen()
  end

  pd.timer.updateTimers()
end
