import { User, ROLES, BODY_REGIONS } from "../models/User.js";
import { CoachApplication } from "../models/CoachApplication.js";
import { Subscription } from "../models/Subscription.js";
import { Exercise } from "../models/Exercise.js";
import { WorkoutSession } from "../models/WorkoutSession.js";
import { MistakeCategory } from "../models/MistakeCategory.js";
import { InjuryRiskProfile } from "../models/InjuryRiskProfile.js";
import { notify } from "../services/notificationService.js";
import { AppError } from "../middlewares/errorHandler.js";

function toPublicUser(user) {
  return {
    id: user.id,
    email: user.email,
    role: user.role,
    profile: user.profile,
    disabledAt: user.disabledAt ?? null,
    createdAt: user.createdAt,
  };
}

export async function getDashboard(req, res, next) {
  try {
    const [users, coaches, activeSubscriptions, pendingCoachApplications, exercises, sessions, usersAtRisk] =
      await Promise.all([
        User.countDocuments({}),
        User.countDocuments({ role: "coach" }),
        Subscription.countDocuments({ status: "active", endDate: { $gt: new Date() } }),
        CoachApplication.countDocuments({ status: "pending" }),
        Exercise.countDocuments({ isActive: true }),
        WorkoutSession.countDocuments({}),
        InjuryRiskProfile.countDocuments({
          "overall.band": { $in: ["elevated", "high"] },
        }),
      ]);

    res.json({
      metrics: {
        users,
        coaches,
        activeSubscriptions,
        pendingCoachApplications,
        activeExercises: exercises,
        loggedSessions: sessions,
        usersAtRisk,
      },
    });
  } catch (err) {
    next(err);
  }
}

// GET /admin/at-risk-users — users with elevated or high injury risk.
export async function getAtRiskUsers(req, res, next) {
  try {
    const band = req.query.band ?? "elevated";
    const validBands = ["moderate", "elevated", "high"];
    if (!validBands.includes(band)) {
      throw new AppError(`band must be one of: ${validBands.join(", ")}`, {
        code: "VALIDATION_ERROR",
      });
    }
    const bandThreshold = { moderate: 1, elevated: 2, high: 3 };
    const matchBands = validBands.filter(
      (b) => bandThreshold[b] >= bandThreshold[band]
    );

    const profiles = await InjuryRiskProfile.find({
      "overall.band": { $in: matchBands },
    })
      .sort({ "overall.score": -1 })
      .limit(50)
      .lean();

    const userIds = profiles.map((p) => p.userId);
    const users = await User.find({ _id: { $in: userIds } })
      .select("email profile.name")
      .lean();
    const userMap = new Map(users.map((u) => [String(u._id), u]));

    const result = profiles.map((p) => {
      const user = userMap.get(String(p.userId));
      const hotRegions = (p.byBodyRegion || [])
        .filter((r) => r.band === "elevated" || r.band === "high")
        .map((r) => ({
          region: r.region,
          score: r.score,
          band: r.band,
          trend: r.trend,
        }));
      return {
        userId: p.userId,
        email: user?.email ?? "unknown",
        name: user?.profile?.name ?? "",
        overall: p.overall,
        hotRegions,
        sessionsConsidered: p.sessionsConsidered,
        acknowledgedAt: p.acknowledgedAt ?? null,
        updatedAt: p.updatedAt,
      };
    });

    res.json({ atRiskUsers: result, total: result.length });
  } catch (err) {
    next(err);
  }
}

// PATCH /admin/at-risk-users/:userId/acknowledge { acknowledged }
// Lets a gym admin triage the alert list by marking a user reviewed/handled.
export async function acknowledgeAtRiskUser(req, res, next) {
  try {
    const acknowledged = req.body?.acknowledged ?? true;
    if (typeof acknowledged !== "boolean") {
      throw new AppError("acknowledged (boolean) is required", {
        code: "VALIDATION_ERROR",
      });
    }
    const update = acknowledged
      ? { acknowledgedAt: new Date(), acknowledgedBy: req.auth.userId }
      : { acknowledgedAt: null, acknowledgedBy: null };
    const profile = await InjuryRiskProfile.findOneAndUpdate(
      { userId: req.params.userId },
      { $set: update },
      { new: true }
    );
    if (!profile) {
      throw new AppError("This user has no injury risk profile yet", {
        statusCode: 404,
        code: "NOT_FOUND",
      });
    }
    res.json({ ok: true, acknowledgedAt: profile.acknowledgedAt ?? null });
  } catch (err) {
    next(err);
  }
}

// POST /admin/at-risk-users/:userId/notify { message }
// Sends an in-app safety note from the gym to the at-risk member.
export async function notifyAtRiskUser(req, res, next) {
  try {
    const message = String(req.body?.message ?? "").trim();
    if (!message) {
      throw new AppError("message is required", { code: "VALIDATION_ERROR" });
    }
    if (message.length > 500) {
      throw new AppError("message must be 500 characters or fewer", {
        code: "VALIDATION_ERROR",
      });
    }
    const user = await User.findById(req.params.userId).select("_id").lean();
    if (!user) {
      throw new AppError("User not found", { statusCode: 404, code: "NOT_FOUND" });
    }
    await notify(req.params.userId, "risk_alert", {
      title: "A note from your gym",
      body: message,
      metadata: { from: "admin", adminId: String(req.auth.userId) },
    });
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
}

export async function listUsers(req, res, next) {
  try {
    const page = Math.max(Number(req.query.page ?? 1), 1);
    const limit = Math.min(Math.max(Number(req.query.limit ?? 20), 1), 100);
    const skip = (page - 1) * limit;
    const role = req.query.role ? String(req.query.role) : null;
    const search = req.query.search ? String(req.query.search).trim() : "";

    const query = {};
    if (role) {
      if (!ROLES.includes(role)) {
        throw new AppError("Invalid role filter", { code: "VALIDATION_ERROR" });
      }
      query.role = role;
    }
    if (search) {
      query.email = { $regex: search, $options: "i" };
    }

    const [items, total] = await Promise.all([
      User.find(query).sort({ createdAt: -1 }).skip(skip).limit(limit),
      User.countDocuments(query),
    ]);

    res.json({
      users: items.map(toPublicUser),
      pagination: { page, limit, total, pages: Math.ceil(total / limit) || 1 },
    });
  } catch (err) {
    next(err);
  }
}

export async function getUserById(req, res, next) {
  try {
    const user = await User.findById(req.params.id);
    if (!user) {
      throw new AppError("User not found", { statusCode: 404, code: "NOT_FOUND" });
    }
    res.json({ user: toPublicUser(user) });
  } catch (err) {
    next(err);
  }
}

export async function updateUserRole(req, res, next) {
  try {
    const { role } = req.body ?? {};

    if (!ROLES.includes(role)) {
      throw new AppError("role must be one of: user, coach, admin", {
        code: "VALIDATION_ERROR",
      });
    }
    const user = await User.findById(req.params.id);
    if (!user) {
      throw new AppError("User not found", { statusCode: 404, code: "NOT_FOUND" });
    }
    if (String(user.id) === String(req.auth.userId)) {
      throw new AppError("Cannot change your own role", {
        statusCode: 400,
        code: "SELF_ROLE_CHANGE",
      });
    }
    user.role = role;
    await user.save();
    res.json({ user: toPublicUser(user) });
  } catch (err) {
    next(err);
  }
}

// DELETE /admin/users/:id — soft-deactivate (ban).
export async function deactivateUser(req, res, next) {
  try {
    if (String(req.params.id) === String(req.auth.userId)) {
      throw new AppError("You cannot deactivate your own account", {
        statusCode: 400,
        code: "SELF_DEACTIVATION",
      });
    }
    const user = await User.findById(req.params.id);
    if (!user) throw new AppError("User not found", { statusCode: 404, code: "NOT_FOUND" });
    user.disabledAt = new Date();
    user.refreshTokenHash = null;
    await user.save();
    res.json({ user: toPublicUser(user), disabled: true });
  } catch (err) {
    next(err);
  }
}

// PATCH /admin/users/:id/status { disabled } — deactivate or reactivate.
export async function setUserStatus(req, res, next) {
  try {
    const { disabled } = req.body ?? {};
    if (typeof disabled !== "boolean") {
      throw new AppError("disabled (boolean) is required", { code: "VALIDATION_ERROR" });
    }
    if (disabled && String(req.params.id) === String(req.auth.userId)) {
      throw new AppError("You cannot deactivate your own account", {
        statusCode: 400,
        code: "SELF_DEACTIVATION",
      });
    }
    const user = await User.findById(req.params.id);
    if (!user) throw new AppError("User not found", { statusCode: 404, code: "NOT_FOUND" });
    user.disabledAt = disabled ? new Date() : null;
    if (disabled) user.refreshTokenHash = null;
    await user.save();
    res.json({ user: toPublicUser(user), disabled });
  } catch (err) {
    next(err);
  }
}

// GET /admin/mistake-categories
export async function listMistakeCategories(req, res, next) {
  try {
    const categories = await MistakeCategory.find({}).sort({ key: 1 });
    res.json({ categories });
  } catch (err) {
    next(err);
  }
}

// POST /admin/mistake-categories — upsert by key (create or update).
export async function upsertMistakeCategory(req, res, next) {
  try {
    const { key, label, appliesTo, bodyRegion, severityWeight, correctiveCue, isActive } =
      req.body ?? {};
    if (!key || !label || !bodyRegion || severityWeight == null) {
      throw new AppError("key, label, bodyRegion and severityWeight are required", {
        code: "VALIDATION_ERROR",
      });
    }
    if (!BODY_REGIONS.includes(bodyRegion)) {
      throw new AppError(`bodyRegion must be one of: ${BODY_REGIONS.join(", ")}`, {
        code: "VALIDATION_ERROR",
      });
    }
    const sw = Number(severityWeight);
    if (!Number.isFinite(sw) || sw < 1 || sw > 5) {
      throw new AppError("severityWeight must be between 1 and 5", { code: "VALIDATION_ERROR" });
    }
    const category = await MistakeCategory.findOneAndUpdate(
      { key: String(key).trim() },
      {
        $set: {
          label: String(label).trim(),
          appliesTo: Array.isArray(appliesTo) ? appliesTo.map(String) : [],
          bodyRegion,
          severityWeight: sw,
          correctiveCue: String(correctiveCue ?? "").trim(),
          ...(isActive !== undefined ? { isActive: Boolean(isActive) } : {}),
        },
      },
      { upsert: true, new: true, setDefaultsOnInsert: true }
    );
    res.json({ category });
  } catch (err) {
    next(err);
  }
}
