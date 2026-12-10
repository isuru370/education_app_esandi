import { initializeApp } from "firebase-admin/app";
import {
  FieldValue,
  getFirestore,
  Transaction,
} from "firebase-admin/firestore";
import { setGlobalOptions } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onMessagePublished } from "firebase-functions/v2/pubsub";
import { onSchedule } from "firebase-functions/v2/scheduler";
import type { androidpublisher_v3 } from "googleapis";

// Initialize Firebase Admin
initializeApp();

// Get Firestore instance
const firestore = getFirestore();

setGlobalOptions({
  region: "asia-south1",
  maxInstances: 10,
  // C1: the default 256 MiB was too small for this codebase at cold start.
  memory: "512MiB",
  timeoutSeconds: 60,
});

const PACKAGE_NAME = "com.nexorait.rank_rise_app";

// ✅ Only premium_monthly (Play Console එකේ තියෙන product ID)
const ALLOWED_PRODUCTS = ["premium_monthly"];

// ✅ Complete V2 response type with all fields
interface SubscriptionPurchaseV2 {
  subscriptionState: string;
  lineItems: Array<{
    expiryTime: string | null;
    productId: string;
    recurringPrice: {
      priceMicros: number;
      currencyCode: string;
    };
  }>;
  startTime: string;
  latestOrderId: string;
  acknowledgementState: string;
  kind: string;
  countryCode?: string;
  developerPayload?: string;
  cancelReason?: string;
  userCancellationTime?: string;
  cancelSurveyResult?: {
    cancelSurveyReason: string;
    userInputCancelReason: string;
  };
  orderId?: string;
  linkedPurchaseToken?: string;
  purchaseType?: number;
  priceChange?: {
    newPrice: {
      priceMicros: number;
      currencyCode: string;
    };
    state: string;
  };
}

// ✅ Google Auth with caching (Fix 6)
let publisherInstance: androidpublisher_v3.Androidpublisher | null = null;

async function getAndroidPublisher(): Promise<androidpublisher_v3.Androidpublisher> {
  if (publisherInstance) {
    return publisherInstance;
  }

  // C1: "googleapis" is huge. Importing it at the top of the file made EVERY
  // function (even ping / submitExam) load it on cold start, which can crash
  // the container before any handler runs (HTTP 500/503). Load it only when
  // a subscription function really needs it.
  const googleapis: any = await import("googleapis");
  const google = googleapis.google ?? googleapis.default?.google;

  const auth = new google.auth.GoogleAuth({
    scopes: ["https://www.googleapis.com/auth/androidpublisher"],
  });

  const publisher: androidpublisher_v3.Androidpublisher = google.androidpublisher({
    version: "v3",
    auth,
  });
  publisherInstance = publisher;

  return publisher;
}

// ✅ Helper functions
function isSubscriptionActive(subscriptionState: string): boolean {
  return subscriptionState === "SUBSCRIPTION_STATE_ACTIVE";
}

function isAcknowledged(ackState: string): boolean {
  return ackState === "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED";
}

function isAutoRenewing(subscriptionState: string): boolean {
  return (
    subscriptionState === "SUBSCRIPTION_STATE_ACTIVE" ||
    subscriptionState === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"
  );
}

// ✅ TEST FUNCTION - Deploy this first to isolate timeout issues
export const ping = onCall(async () => {
  return {
    success: true,
    message: "Ping successful!",
    timestamp: new Date().toISOString(),
  };
});

// ✅ Main verification function
export const verifySubscription = onCall(async (request) => {
  const uid = request.auth?.uid;

  if (!uid) {
    throw new HttpsError("unauthenticated", "User must be logged in.");
  }

  const purchaseToken = request.data.purchaseToken as string | undefined;
  const productId = request.data.productId as string | undefined;

  if (!purchaseToken) {
    throw new HttpsError("invalid-argument", "Purchase token is required.");
  }

  if (!productId) {
    throw new HttpsError("invalid-argument", "Product ID is required.");
  }

  // ✅ Validate product ID
  if (!ALLOWED_PRODUCTS.includes(productId)) {
    throw new HttpsError("invalid-argument", "Invalid product ID.");
  }

  try {
    const publisher = await getAndroidPublisher();

    const response = await publisher.purchases.subscriptionsv2.get({
      packageName: PACKAGE_NAME,
      token: purchaseToken,
    });

    const subscription = response.data as SubscriptionPurchaseV2;

    if (!subscription) {
      throw new HttpsError("not-found", "Subscription not found.");
    }

    const isActive = isSubscriptionActive(subscription.subscriptionState);
    const isAutoRenew = isAutoRenewing(subscription.subscriptionState);

    let expiryDate: Date | null = null;
    let recurringPrice = 0;
    let currencyCode = "LKR";

    if (subscription.lineItems && subscription.lineItems.length > 0) {
      const lineItem = subscription.lineItems[0];

      if (lineItem.expiryTime) {
        expiryDate = new Date(lineItem.expiryTime);
      }

      if (lineItem.recurringPrice) {
        recurringPrice = lineItem.recurringPrice.priceMicros / 1000000;
        currencyCode = lineItem.recurringPrice.currencyCode;
      }
    }

    if (expiryDate && expiryDate.getTime() < Date.now() && isActive) {
      throw new HttpsError("failed-precondition", "Subscription has expired.");
    }

    const acknowledged = isAcknowledged(subscription.acknowledgementState);
    let ackAttempts = 0;
    const maxAckAttempts = 3;

    // ✅ FIX 1: Use subscriptionsv2 acknowledge if available, fallback to v1
    if (!acknowledged) {
      while (ackAttempts < maxAckAttempts) {
        try {
          await publisher.purchases.subscriptions.acknowledge({
            packageName: PACKAGE_NAME,
            subscriptionId: productId,
            token: purchaseToken,
          });

          break;
        } catch (ackError: any) {
          ackAttempts++;

          if (ackAttempts >= maxAckAttempts) {
            console.error("Failed to acknowledge after 3 attempts:", ackError);

            throw new HttpsError(
              "internal",
              "Failed to acknowledge subscription.",
            );
          }

          await new Promise((resolve) => setTimeout(resolve, 500));
        }
      }
    }
    const existingSubs = await firestore
      .collection("subscriptions")
      .where("purchaseToken", "==", purchaseToken)
      .limit(1)
      .get();

    await firestore.runTransaction(async (transaction: Transaction) => {
      const userRef = firestore.collection("users").doc(uid);
      transaction.set(
        userRef,
        {
          isPremium: isActive,
          premiumExpiry: expiryDate,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );

      // ✅ FIX 3: Log if orderId is missing
      const orderId = subscription.latestOrderId || subscription.orderId || "";
      if (!orderId) {
        console.warn("⚠️ No orderId found for subscription:", purchaseToken);
      }

      if (!existingSubs.empty) {
        const subDoc = existingSubs.docs[0];
        transaction.set(
          subDoc.ref,
          {
            uid: uid,
            purchaseToken: purchaseToken,
            productId: productId,
            orderId: orderId,
            state: isActive ? "active" : "inactive",
            expiryDate: expiryDate,
            acknowledgementState: subscription.acknowledgementState,
            autoRenewing: isAutoRenew,
            subscriptionState: subscription.subscriptionState,
            recurringPrice: recurringPrice,
            currencyCode: currencyCode,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        );
      } else {
        const subRef = firestore.collection("subscriptions").doc();
        transaction.set(subRef, {
          uid: uid,
          purchaseToken: purchaseToken,
          productId: productId,
          orderId: orderId,
          state: isActive ? "active" : "inactive",
          expiryDate: expiryDate,
          acknowledgementState: subscription.acknowledgementState,
          autoRenewing: isAutoRenew,
          subscriptionState: subscription.subscriptionState,
          recurringPrice: recurringPrice,
          currencyCode: currencyCode,
          createdAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
    });

    return {
      success: true,
      valid: isActive,
      uid,
      purchaseToken,
      productId,
      expiryDate: expiryDate?.toISOString() || null,
      acknowledged: acknowledged || ackAttempts > 0,
      autoRenewing: isAutoRenew,
    };
  } catch (error: any) {
    console.error("Subscription verification error:", error);

    if (error.code === 404) {
      throw new HttpsError("not-found", "Purchase token not found.");
    }
    if (error.code === 403) {
      throw new HttpsError("permission-denied", "Permission denied.");
    }
    if (error.code === 410) {
      throw new HttpsError(
        "failed-precondition",
        "Subscription cancelled or expired.",
      );
    }

    throw new HttpsError("internal", "Subscription verification failed.");
  }
});

// ✅ Check subscription status
export const checkSubscriptionStatus = onCall(async (request) => {
  const uid = request.auth?.uid;

  if (!uid) {
    throw new HttpsError("unauthenticated", "User must be logged in.");
  }

  const purchaseToken = request.data.purchaseToken as string | undefined;

  if (!purchaseToken) {
    throw new HttpsError("invalid-argument", "Purchase token is required.");
  }

  try {
    const publisher = await getAndroidPublisher();

    const response = await publisher.purchases.subscriptionsv2.get({
      packageName: PACKAGE_NAME,
      token: purchaseToken,
    });

    const subscription = response.data as SubscriptionPurchaseV2;

    if (!subscription) {
      throw new HttpsError("not-found", "Subscription not found.");
    }

    const isActive = isSubscriptionActive(subscription.subscriptionState);
    const isAutoRenew = isAutoRenewing(subscription.subscriptionState);
    let expiryDate: Date | null = null;

    if (subscription.lineItems && subscription.lineItems.length > 0) {
      const lineItem = subscription.lineItems[0];
      if (lineItem.expiryTime) {
        expiryDate = new Date(lineItem.expiryTime);
      }
    }

    return {
      success: true,
      isActive,
      autoRenewing: isAutoRenew,
      expiryDate: expiryDate?.toISOString() || null,
      subscriptionState: subscription.subscriptionState,
      acknowledged: isAcknowledged(subscription.acknowledgementState),
    };
  } catch (error: any) {
    console.error("Status check error:", error);
    throw new HttpsError("internal", "Failed to check subscription status.");
  }
});

// ✅ RTDN Handler - Real Time Developer Notifications via Pub/Sub
export const handleSubscriptionNotification = onMessagePublished(
  {
    topic: "subscription-notifications",
    retry: true,
  },
  async (_event) => {
    const message = _event.data?.message;
    if (!message || !message.data) {
      console.error("Invalid message received");
      return;
    }

    try {
      const data = JSON.parse(Buffer.from(message.data, "base64").toString());

      // ✅ FIX 4: Handle different notification structures
      const purchaseToken = data.purchaseToken || data.token;
      let productId = data.productId || data.subscriptionId || data.product;
      const notificationType = data.notificationType || data.type;

      // Log the raw data for debugging
      console.log("📨 RTDN Data:", JSON.stringify(data, null, 2));

      if (!purchaseToken || !productId || !notificationType) {
        console.error("Missing required fields in notification:", {
          purchaseToken,
          productId,
          notificationType,
        });
        return;
      }

      // Clean productId if it has version suffix (e.g., "premium_monthly:123" -> "premium_monthly")
      if (productId.includes(":")) {
        productId = productId.split(":")[0];
      }

      const publisher = await getAndroidPublisher();

      const response = await publisher.purchases.subscriptionsv2.get({
        packageName: PACKAGE_NAME,
        token: purchaseToken,
      });

      const subscription = response.data as SubscriptionPurchaseV2;

      if (!subscription) {
        console.error("Subscription not found for token:", purchaseToken);
        return;
      }

      const isActive = isSubscriptionActive(subscription.subscriptionState);
      const isAutoRenew = isAutoRenewing(subscription.subscriptionState);
      let expiryDate: Date | null = null;

      if (subscription.lineItems && subscription.lineItems.length > 0) {
        const lineItem = subscription.lineItems[0];
        if (lineItem.expiryTime) {
          expiryDate = new Date(lineItem.expiryTime);
        }
      }

      const existingSubs = await firestore
        .collection("subscriptions")
        .where("purchaseToken", "==", purchaseToken)
        .limit(1)
        .get();

      if (existingSubs.empty) {
        console.error("No subscription found for token:", purchaseToken);
        return;
      }

      const subDoc = existingSubs.docs[0];
      const subData = subDoc.data();

      await firestore.runTransaction(async (transaction: Transaction) => {
        const userRef = firestore.collection("users").doc(subData.uid);
        transaction.set(
          userRef,
          {
            isPremium: isActive,
            premiumExpiry: expiryDate,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        );

        transaction.set(
          subDoc.ref,
          {
            state: isActive ? "active" : "inactive",
            expiryDate: expiryDate,
            autoRenewing: isAutoRenew,
            subscriptionState: subscription.subscriptionState,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        );
      });

      console.log(`✅ Processed ${notificationType} for ${subData.uid}`);
    } catch (error) {
      console.error("RTDN handler error:", error);
      throw error;
    }
  },
);

// ✅ Cloud Scheduler - Fixed with correct options
export const cleanExpiredSubscriptions = onSchedule(
  {
    schedule: "0 * * * *",
    timeZone: "Asia/Colombo",
  },
  async (_event) => {
    try {
      const now = new Date();

      // ✅ FIX 5: Only query documents that have expiryDate
      const expiredSubs = await firestore
        .collection("subscriptions")
        .where("state", "==", "active")
        .where("expiryDate", "<", now)
        .get();

      let updatedCount = 0;

      for (const doc of expiredSubs.docs) {
        const data = doc.data();

        try {
          const publisher = await getAndroidPublisher();

          const response = await publisher.purchases.subscriptionsv2.get({
            packageName: PACKAGE_NAME,
            token: data.purchaseToken,
          });

          const subscription = response.data as SubscriptionPurchaseV2;

          const isActive = isSubscriptionActive(subscription.subscriptionState);

          if (!isActive) {
            const userRef = firestore.collection("users").doc(data.uid);

            await userRef.set(
              {
                isPremium: false,
                premiumExpiry: null,
                updatedAt: FieldValue.serverTimestamp(),
              },
              { merge: true },
            );

            await doc.ref.set(
              {
                state: "expired",
                updatedAt: FieldValue.serverTimestamp(),
              },
              { merge: true },
            );

            updatedCount++;
          }
        } catch (error) {
          console.error(`Error checking subscription ${doc.id}:`, error);
        }
      }

      console.log(`✅ Cleaned ${updatedCount} expired subscriptions`);

      return;
    } catch (error) {
      console.error("Clean expired subscriptions error:", error);

      throw error;
    }
  },
);

// ✅ Get user's current subscription status
export const getUserSubscriptionStatus = onCall(async (request) => {
  const uid = request.auth?.uid;

  if (!uid) {
    throw new HttpsError("unauthenticated", "User must be logged in.");
  }

  try {
    const subscriptions = await firestore
      .collection("subscriptions")
      .where("uid", "==", uid)
      .orderBy("createdAt", "desc")
      .limit(1)
      .get();

    if (subscriptions.empty) {
      return {
        hasSubscription: false,
        isActive: false,
        userData: null,
      };
    }

    const subDoc = subscriptions.docs[0];
    const subData = subDoc.data();

    const publisher = await getAndroidPublisher();
    const response = await publisher.purchases.subscriptionsv2.get({
      packageName: PACKAGE_NAME,
      token: subData.purchaseToken,
    });

    const subscription = response.data as SubscriptionPurchaseV2;
    const isActive = isSubscriptionActive(subscription.subscriptionState);
    const isAutoRenew = isAutoRenewing(subscription.subscriptionState);
    let expiryDate: Date | null = null;

    if (subscription.lineItems && subscription.lineItems.length > 0) {
      const lineItem = subscription.lineItems[0];
      if (lineItem.expiryTime) {
        expiryDate = new Date(lineItem.expiryTime);
      }
    }

    // ✅ Fixed precedence bug
    if (isActive !== (subData.state === "active")) {
      await firestore.runTransaction(async (transaction: Transaction) => {
        const userRef = firestore.collection("users").doc(uid);
        transaction.set(
          userRef,
          {
            isPremium: isActive,
            premiumExpiry: expiryDate,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        );

        transaction.set(
          subDoc.ref,
          {
            state: isActive ? "active" : "inactive",
            expiryDate: expiryDate,
            autoRenewing: isAutoRenew,
            subscriptionState: subscription.subscriptionState,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        );
      });
    }

    return {
      hasSubscription: true,
      isActive: isActive,
      autoRenewing: isAutoRenew,
      expiryDate: expiryDate?.toISOString() || null,
      productId: subData.productId,
      userData: {
        isPremium: isActive,
        premiumExpiry: expiryDate,
      },
    };
  } catch (error: any) {
    console.error("Get user subscription error:", error);
    throw new HttpsError("internal", "Failed to get subscription status.");
  }
});

// ✅ Cancel subscription in database (not Google Play)
export const cancelSubscriptionInDatabase = onCall(async (request) => {
  const uid = request.auth?.uid;

  if (!uid) {
    throw new HttpsError("unauthenticated", "User must be logged in.");
  }

  const purchaseToken = request.data.purchaseToken as string | undefined;

  if (!purchaseToken) {
    throw new HttpsError("invalid-argument", "Purchase token is required.");
  }

  try {
    const subSnapshot = await firestore
      .collection("subscriptions")
      .where("purchaseToken", "==", purchaseToken)
      .where("uid", "==", uid)
      .limit(1)
      .get();

    if (subSnapshot.empty) {
      throw new HttpsError("not-found", "Subscription not found.");
    }

    const subDoc = subSnapshot.docs[0];

    await firestore.runTransaction(async (transaction: Transaction) => {
      const userRef = firestore.collection("users").doc(uid);
      transaction.set(
        userRef,
        {
          isPremium: false,
          premiumExpiry: null,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );

      transaction.set(
        subDoc.ref,
        {
          state: "cancelled",
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    });

    return {
      success: true,
      message: "Subscription marked as cancelled in database.",
    };
  } catch (error: any) {
    console.error("Cancel subscription error:", error);
    throw new HttpsError("internal", "Failed to cancel subscription.");
  }
});

// ============================================================
// SUBMIT EXAM FUNCTION
// ============================================================

export const submitExam = onCall(async (request) => {
  const userId = request.auth?.uid;

  if (!userId) {
    throw new HttpsError("unauthenticated", "User must be logged in.");
  }

  const attemptId = request.data?.attemptId;

  if (!attemptId || typeof attemptId !== "string") {
    throw new HttpsError("invalid-argument", "attemptId is required.");
  }

  try {
    const attemptRef = firestore.collection("exam_attempts").doc(attemptId);

    const attemptSnap = await attemptRef.get();

    if (!attemptSnap.exists) {
      throw new HttpsError("not-found", "Exam attempt not found.");
    }

    const attempt = attemptSnap.data();

    if (!attempt) {
      throw new HttpsError("not-found", "Exam attempt data not found.");
    }

    // Make sure this attempt belongs to the logged-in user.
    if (attempt.userId !== userId) {
      throw new HttpsError(
        "permission-denied",
        "This attempt does not belong to this user.",
      );
    }

    // Prevent submitting the same exam twice.
    if (attempt.status === "completed") {
      throw new HttpsError(
        "already-exists",
        "This exam has already been submitted.",
      );
    }

    const paperId = attempt.paperId;

    if (!paperId || typeof paperId !== "string") {
      throw new HttpsError(
        "failed-precondition",
        "Paper ID is missing from the attempt.",
      );
    }

    // Get all questions with correct answers.
    const questionsSnap = await firestore
      .collection("exam_papers")
      .doc(paperId)
      .collection("questions")
      .orderBy("questionNo")
      .get();

    if (questionsSnap.empty) {
      throw new HttpsError("not-found", "No questions found for this exam.");
    }

    // Get user's saved answers.
    const answersSnap = await attemptRef.collection("answers").get();

    const userAnswers = new Map<string, string>();

    for (const doc of answersSnap.docs) {
      const data = doc.data();

      if (data.selectedAnswer) {
        userAnswers.set(doc.id, String(data.selectedAnswer).toUpperCase());
      }
    }

    let correctAnswers = 0;
    let wrongAnswers = 0;
    let unanswered = 0;

    // Calculate result.
    for (const questionDoc of questionsSnap.docs) {
      const question = questionDoc.data();

      const correctAnswer = String(question.correctAnswer ?? "").toUpperCase();

      const userAnswer = userAnswers.get(questionDoc.id);

      if (!userAnswer) {
        unanswered++;
        continue;
      }

      if (userAnswer === correctAnswer) {
        correctAnswers++;
      } else {
        wrongAnswers++;
      }
    }

    const totalQuestions = questionsSnap.size;

    let percentage = 0;

    if (totalQuestions > 0) {
      percentage = (correctAnswers / totalQuestions) * 100;
    }

    const roundedPercentage = Number(percentage.toFixed(2));

    // Create result document.
    const resultRef = firestore.collection("exam_results").doc();

    await resultRef.set({
      userId: userId,
      paperId: paperId,
      attemptId: attemptId,
      score: correctAnswers,
      totalQuestions: totalQuestions,
      correctAnswers: correctAnswers,
      wrongAnswers: wrongAnswers,
      unanswered: unanswered,
      percentage: roundedPercentage,
      completedAt: FieldValue.serverTimestamp(),
    });

    // Mark attempt as completed.
    await attemptRef.update({
      status: "completed",
      resultId: resultRef.id,
      completedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    console.log(`✅ Exam submitted successfully: ${attemptId}`);

    return {
      success: true,
      resultId: resultRef.id,
      score: correctAnswers,
      totalQuestions: totalQuestions,
      correctAnswers: correctAnswers,
      wrongAnswers: wrongAnswers,
      unanswered: unanswered,
      percentage: roundedPercentage,
    };
  } catch (error: any) {
    console.error("Submit exam error:", error);

    if (error instanceof HttpsError) {
      throw error;
    }

    throw new HttpsError("internal", "Failed to submit exam.");
  }
});


// ============================================================
// AI ASSISTANT (H3)
// The Gemini key lives on the server as a secret, so it can not be
// extracted from the app. Set it once with:
//   firebase functions:secrets:set GEMINI_API_KEY
// ============================================================

const GEMINI_API_KEY = defineSecret("GEMINI_API_KEY");
const GEMINI_MODEL = "gemini-2.5-flash";

interface ChatTurn {
  role: "user" | "model";
  text: string;
}

export const askAI = onCall(
  { secrets: [GEMINI_API_KEY], timeoutSeconds: 120 },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Please log in to use the AI Assistant.");
    }

    // Admin can switch the AI Assistant off for everyone
    // (app_config/settings.aiEnabled) or for one user (users/{uid}.aiEnabled).
    const [configSnap, userSnap] = await Promise.all([
      firestore.collection("app_config").doc("settings").get(),
      firestore.collection("users").doc(request.auth.uid).get(),
    ]);
    const isAdminUser = userSnap.exists && userSnap.get("userType") === "admin";
    if (!isAdminUser && configSnap.exists && configSnap.get("aiEnabled") === false) {
      throw new HttpsError(
        "failed-precondition",
        "The AI Assistant is switched off right now.",
      );
    }
    if (!isAdminUser && userSnap.exists && userSnap.get("aiEnabled") === false) {
      throw new HttpsError(
        "permission-denied",
        "The AI Assistant is not enabled for your account.",
      );
    }

    const message = String(request.data?.message ?? "").trim();
    if (!message) {
      throw new HttpsError("invalid-argument", "Please type a question.");
    }
    if (message.length > 4000) {
      throw new HttpsError("invalid-argument", "Your question is too long.");
    }

    const rawHistory: unknown[] = Array.isArray(request.data?.history) ?
      request.data.history : [];
    const history: ChatTurn[] = rawHistory
      .slice(-20)
      .map((h: any): ChatTurn => ({
        role: h?.role === "model" ? "model" : "user",
        text: String(h?.text ?? "").slice(0, 4000),
      }))
      .filter((h: ChatTurn) => h.text.length > 0);

    const turns: ChatTurn[] = [...history, { role: "user", text: message }];
    const contents = turns.map((t) => ({
      role: t.role,
      parts: [{ text: t.text }],
    }));

    const url = "https://generativelanguage.googleapis.com/v1beta/models/" +
      `${GEMINI_MODEL}:generateContent`;

    const response = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": GEMINI_API_KEY.value(),
      },
      body: JSON.stringify({
        systemInstruction: {
          parts: [{
            text: "You are Rank Rise, a friendly study assistant for school " +
              "students in Sri Lanka. Explain simply and step by step.",
          }],
        },
        contents,
        generationConfig: { temperature: 0.7, maxOutputTokens: 2048 },
      }),
    });

    if (!response.ok) {
      console.error("Gemini error", response.status, await response.text());
      throw new HttpsError("unavailable", "The AI Assistant is busy. Please try again.");
    }

    const json: any = await response.json();
    const text: string = (json?.candidates?.[0]?.content?.parts ?? [])
      .map((p: any) => p?.text ?? "")
      .join("")
      .trim();

    return { text: text || "Sorry, I could not answer that. Please try again." };
  },
);
