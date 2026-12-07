pipeline {
  agent any

  stages {
    stage('Clean Up') {
      steps {
        cleanWs()
      }
    }
    stage('Checkout') {
      steps {
        git branch: 'master',
          url: 'https://github.com/abdulkhadarmm/full-stack_chatApp.git'
      }
    }
    stage('Validate Config') {
      steps {
        sh '''
          if [ -f /opt/chatapp/.env ]; then
            cp /opt/chatapp/.env .env
          fi
          docker compose config -q
        '''
      }
    }
    stage('Build and Deploy') {
      steps {
        sh 'docker compose up -d --build'
      }
    }
  }
}
