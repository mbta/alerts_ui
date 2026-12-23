import * as Sentry from '@sentry/browser'
import { fullStoryIntegration } from '@sentry/fullstory'
import { getMetaContent } from "./utils";
import { FullStory, init as initFullStory } from "@fullstory/browser";

// FullStory
const fullStoryOrgId = getMetaContent("fullStoryOrgId");
const userEmail = getMetaContent("userEmail");
const userName = getMetaContent("userName");

if (fullStoryOrgId !== null && userEmail !== null && userName != null) {
  console.log("Initializing Fullstory")
  initFullStory({ orgId: fullStoryOrgId });
  FullStory("setIdentity", {
    uid: userEmail,
    properties: {
      displayName: userName,
      email: userEmail,
    },
  });
}

// Sentry
const sentryDsn = getMetaContent("sentryDsn")
const sentryOrgSlug = getMetaContent("sentryOrgSlug")
const sentryEnv = getMetaContent("environment")
Sentry.init({
  dsn: sentryDsn,
  environment: sentryEnv,
  integrations: [
    fullStoryIntegration(sentryOrgSlug, { client: FullStory })
  ]
})
