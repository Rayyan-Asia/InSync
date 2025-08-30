# InSync
InSync is a script designed to automate the synchronization of development branches with the main release branch. It ensures that all development branches are up-to-date with the latest changes from the release branch and handles merge conflicts by creating merge requests and notifying the respective developers via Slack.

## Features
- Automatically merges the release branch into development branches.
- Creates merge requests for branches with conflicts.
- Sends Slack notifications to developers about merge conflicts.
- Uses a CSV file to configure branch-specific details.

---

## Prerequisites
Before running the script, ensure the following tools are installed:
- **Git**: For branch management and merging.
- **cURL**: For interacting with GitLab and Slack APIs.
- **jq**: For parsing JSON responses from GitLab API.

---

## Configuration

### 1. Environment Variables
The script requires the following environment variables to be set:
- **`GITLAB_TOKEN`**: A GitLab personal access token with API access.
- **`CI_PROJECT_ID`**: The GitLab project ID where the branches are hosted.
- **`WEBHOOK_URL`**: The Slack webhook URL for sending notifications.

To set these variables, use the `export` command:
```bash
export GITLAB_TOKEN="your_gitlab_token"
export CI_PROJECT_ID="your_project_id"
export WEBHOOK_URL="your_slack_webhook_url"
```

### 2. CSV File
The script reads branch-specific details from a CSV file. By default, it uses demobranches.csv. The CSV file must have the following format:
```
branch,username,name,id
```
- branch: The name of the development branch.
- username: The GitLab username of the developer responsible for the branch.
- name: The full name of the developer.
- id: The Slack ID of the developer for notifications.

Example: 
```
branch,username,name,id
devRayyan,rayyanAsia,Rayyan Asia,XXXXXXXX
```

### 3. Git Configuration
```
git config --global user.email "your_email@example.com"
git config --global user.name "Your Name"
```

## Usage
1. Add a job to the pipeline in gitlab
2. In the new Job call the sync-dev-branches.sh script
3. Alter the script and add all the configurations
4. Change the path to find the CSV file that has all the branch information
